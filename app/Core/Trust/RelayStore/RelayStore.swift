import Foundation

public struct RelayStore: Hashable, Sendable {
    struct Record: Codable, Equatable {
        let blossom: String
        let listings: [StoreListing]
        let checked: Date
    }

    public static let standardRelay = "wss://relay.openspot.sh"
    public static let standardBlossom = "https://blossom.openspot.sh"
    static let checkEvery: TimeInterval = 600
    static let lockPause: Duration = .milliseconds(20)
    static let keptName = "relay"
    static let recorded = "store:"

    public let relay: URL
    public let blossom: URL
    public let folder: URL

    public init(relay: URL, blossom: URL, keptIn stores: URL) {
        self.relay = relay
        self.blossom = blossom
        folder = stores.appendingPathComponent(Self.keptName, isDirectory: true)
    }

    public static func standard(environment: [String: String], config: Config, keptIn stores: URL) -> RelayStore {
        let given = { (name: String, kept: String?, standard: String) -> URL in
            let text = environment[name].flatMap { $0.isEmpty ? nil : $0 } ?? kept ?? standard
            return URL(string: text) ?? URL(string: standard)!
        }
        return RelayStore(
            relay: given("OPENSPOT_RELAY", config.storeRelay, standardRelay), blossom: given("OPENSPOT_BLOSSOM", config.storeBlossom, standardBlossom),
            keptIn: stores
        )
    }

    public static func == (one: RelayStore, other: RelayStore) -> Bool {
        one.folder == other.folder
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(folder)
    }

    public var name: String {
        relay.host() ?? relay.absoluteString
    }

    private var recordURL: URL {
        folder.deletingLastPathComponent().appendingPathComponent(".\(folder.lastPathComponent).json")
    }

    private var lockURL: URL {
        folder.deletingLastPathComponent().appendingPathComponent(".\(folder.lastPathComponent).lock")
    }

    func readRecord() -> Record? {
        (try? Data(contentsOf: recordURL)).flatMap { try? JSONDecoder().decode(Record.self, from: $0) }
    }

    func holdsCopy() -> Bool {
        var isFolder: ObjCBool = false
        return FileManager.default.fileExists(atPath: folder.path, isDirectory: &isFolder) && isFolder.boolValue && readRecord() != nil
    }

    func listing(named name: String) -> StoreListing? {
        readRecord()?.listings.first { $0.folder == name }
    }

    func listing(event: String) -> StoreListing? {
        readRecord()?.listings.first { $0.event == event }
    }

    @discardableResult
    public func refresh(network: StoreNetwork, now: Date, force: Bool = false) async throws -> Bool {
        try FileManager.default.createDirectory(at: lockURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let lock = open(lockURL.path, O_RDWR | O_CREAT | O_CLOEXEC, 0o644)
        guard lock >= 0 else { throw CocoaError(.fileWriteNoPermission, userInfo: [NSFilePathErrorKey: lockURL.path]) }
        defer { close(lock) }
        while flock(lock, LOCK_EX | LOCK_NB) != 0 { try await Task.sleep(for: Self.lockPause) }
        let record = readRecord()
        if !force, holdsCopy(), let record, abs(now.timeIntervalSince(record.checked)) < Self.checkEvery { return false }
        let events = try await network.relay(relay).events(RelayFilter(kinds: [StoreRelease.kind]), signedIn: nil)
        let releases = Self.newest(events.compactMap { try? StoreRelease(event: $0) })
        let listings = try await keep(releases, from: network.blobs(blossom), over: record)
        let next = Record(blossom: blossom.absoluteString, listings: listings, checked: now)
        try JSONEncoder().encode(next).write(to: recordURL, options: .atomic)
        return record?.listings != next.listings
    }

    private static func newest(_ releases: [StoreRelease]) -> [StoreRelease] {
        var newest: [String: StoreRelease] = [:]
        for release in releases {
            let key = release.last.spot + "@" + release.proof.owner.id
            let isNewer = newest[key].map { ($0.last.version, $0.event.createdAt) < (release.last.version, release.event.createdAt) } ?? true
            if isNewer { newest[key] = release }
        }
        return newest.values.sorted { ($0.last.spot, $0.proof.owner.id) < ($1.last.spot, $1.proof.owner.id) }
    }

    private func keep(_ releases: [StoreRelease], from server: BlobServer, over record: Record?) async throws -> [StoreListing] {
        let parent = folder.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
        let work = try FileManager.default.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: parent, create: true)
        defer { try? FileManager.default.removeItem(at: work) }
        let kept = work.appendingPathComponent("kept", isDirectory: true)
        try FileManager.default.createDirectory(at: kept, withIntermediateDirectories: true)
        var taken = Set<String>()
        var listings: [StoreListing] = []
        for release in releases {
            if let before = record?.listings.first(where: { $0.event == release.id }), FileManager.default.fileExists(atPath: folder.appendingPathComponent(before.folder).path),
               taken.insert(SpotID(path: before.folder).name).inserted {
                try FileManager.default.copyItem(at: folder.appendingPathComponent(before.folder), to: kept.appendingPathComponent(before.folder))
                listings.append(before)
                continue
            }
            let stem = SpotID(release.last.spot).name
            let free = taken.contains(stem) ? SpotID.free(after: stem, isTaken: taken.contains) : stem
            taken.insert(free)
            let name = SpotID(free).folderName
            try await Self.writeCard(of: release, to: kept.appendingPathComponent(name, isDirectory: true), from: server)
            listings.append(StoreListing(spot: release.last.spot, account: release.proof.owner.id, folder: name, event: release.id, line: release.event.line))
        }
        try Task.checkCancellation()
        if FileManager.default.fileExists(atPath: folder.path) { try FileManager.default.moveItem(at: folder, to: work.appendingPathComponent("old", isDirectory: true)) }
        try FileManager.default.moveItem(at: kept, to: folder)
        return listings
    }

    private static func writeCard(of release: StoreRelease, to place: URL, from server: BlobServer) async throws {
        let named = Dictionary(release.last.files.map { ($0.path, $0) }) { first, _ in first }
        var files = [Manifest.fileName: Data(release.manifest.utf8)]
        let readme = Data(release.last.readme.utf8)
        if named[Readme.name]?.hash == FileHash.name(of: readme) { files[Readme.name] = readme }
        let pictures = release.last.readme.matches(of: #/!\[[^\]]*\]\(([^)\s]+)\)/#).map { String($0.1) }
        for path in Set(pictures) {
            guard let file = named[path], let data = try? await fetch(file.hash, from: server) else { continue }
            files[path] = data
        }
        for file in release.last.files where file.isExecutable && files[file.path] == nil { files[file.path] = Data() }
        for (path, data) in files where SpotPackage.isSafe(entry: path) {
            let url = place.appendingPathComponent(path)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: url)
            try FileManager.default.setAttributes([.posixPermissions: named[path]?.isExecutable == true ? 0o755 : 0o644], ofItemAtPath: url.path)
        }
    }

    func fetch(_ name: String, network: StoreNetwork, reuse: @escaping (String) -> Data? = { _ in nil }) async throws {
        let place = folder.appendingPathComponent(name, isDirectory: true)
        guard let record = readRecord(), let listing = record.listings.first(where: { $0.folder == name }) else { return }
        let release = try StoreRelease(event: NostrEvent(line: listing.line))
        if SpotProof(installedIn: place)?.last.id == release.last.id { return }
        let server = network.blobs(URL(string: record.blossom) ?? blossom)
        let take = { (hash: String) async throws -> Data? in
            if let data = reuse(hash), FileHash.name(of: data) == hash { return data }
            return try await Self.fetch(hash, from: server)
        }
        var found: [String: Data] = [:]
        for file in release.last.files where found[file.hash] == nil {
            guard let data = try await take(file.hash) else {
                throw SpotError.fault("The store's Blossom server has no file \(file.path) of \(release.title), so Openspot took nothing.")
            }
            found[file.hash] = data
        }
        for hash in release.proof.hashes where found[hash] == nil {
            found[hash] = try? await take(hash)
        }
        for chop in release.proof.releases.compactMap(\.chop) {
            for hash in found[chop].flatMap(ChopFiles.init(json:))?.blobHashes ?? [] where found[hash] == nil {
                found[hash] = try? await take(hash)
            }
        }
        let files = release.last.files.sorted { $0.path < $1.path }.map { file in
            SpotPackage.File(path: name + "/" + file.path, isExecutable: file.isExecutable, contents: found[file.hash] ?? Data())
        }
        let package = try SpotPackage(files: files).proving(release.proof) { found[$0] }
        _ = try package.checkedProof()
        let work = try FileManager.default.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: folder, create: true)
        defer { try? FileManager.default.removeItem(at: work) }
        try package.write(to: work.appendingPathComponent("spot", isDirectory: true))
        if FileManager.default.fileExists(atPath: place.path) { try FileManager.default.moveItem(at: place, to: work.appendingPathComponent("card", isDirectory: true)) }
        try FileManager.default.moveItem(at: work.appendingPathComponent("spot", isDirectory: true).appendingPathComponent(name), to: place)
    }

    private static func fetch(_ hash: String, from server: BlobServer) async throws -> Data? {
        let hex = FileHash.blobName(of: hash)
        guard let data = try await server.blob(hex) else { return nil }
        guard FileHash.name(of: data) == hash else {
            throw SpotError.fault("The store's Blossom server gave a file whose sha256 is not \(hex), so Openspot took nothing.")
        }
        return data
    }
}
