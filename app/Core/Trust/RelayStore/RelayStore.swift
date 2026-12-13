import Foundation

public struct RelayStore: Hashable, Sendable {
    struct Record: Codable, Equatable {
        let blossom: String
        let listings: [StoreListing]
        let checked: Date
    }

    public static let checkEvery: TimeInterval = 600
    public static let checkOnOpen: TimeInterval = 30
    static let lockPause: Duration = .milliseconds(20)
    static let keptName = "relay"

    public let relay: URL
    public let blossom: URL
    public let folder: URL

    public init(relay: URL, blossom: URL, keptIn stores: URL, isDefault: Bool = true) {
        self.relay = relay
        self.blossom = blossom
        let name = isDefault ? Self.keptName : Self.keptName + "-" + (relay.host() ?? "") + (relay.port.map { "-\($0)" } ?? "")
        folder = stores.appendingPathComponent(name, isDirectory: true)
    }

    public init?(address: StoreAddress, keptIn stores: URL, isDefault: Bool) {
        guard let relay = URL(string: address.relay), let blossom = URL(string: address.blossom) else { return nil }
        self.init(relay: relay, blossom: blossom, keptIn: stores, isDefault: isDefault)
    }

    public static func all(
        environment: [String: String],
        config: Config,
        keptIn stores: URL,
        devState: String? = Bundle.main.object(forInfoDictionaryKey: "OpenspotDevState") as? String
    ) -> [RelayStore] {
        let addresses = addresses(environment: environment, config: config, devState: devState)
        return [defaultStore(environment: environment, config: config, keptIn: stores, devState: devState)] + addresses.added.compactMap { RelayStore(address: $0, keptIn: stores, isDefault: false) }
    }

    public static func addresses(
        environment: [String: String],
        config: Config,
        devState: String? = Bundle.main.object(forInfoDictionaryKey: "OpenspotDevState") as? String
    ) -> DefaultedList<StoreAddress> {
        let base = config.defaultStore ?? OpenspotServers.of(devState: devState).store
        let given = { (name: String) in environment[name].flatMap { $0.isEmpty ? nil : $0 } }
        let first = StoreAddress(relay: given("OPENSPOT_RELAY") ?? base.relay, blossom: given("OPENSPOT_BLOSSOM") ?? base.blossom)
        return DefaultedList(defaults: [first], added: config.stores, key: \.relay)
    }

    public static func defaultStore(
        environment: [String: String],
        config: Config,
        keptIn stores: URL,
        devState: String? = Bundle.main.object(forInfoDictionaryKey: "OpenspotDevState") as? String
    ) -> RelayStore {
        let address = addresses(environment: environment, config: config, devState: devState).defaults[0]
        return RelayStore(address: address, keptIn: stores, isDefault: true) ?? RelayStore(address: OpenspotServers.of(devState: devState).store, keptIn: stores, isDefault: true)!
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

    func update(of release: String, by account: String) -> StoreListing? {
        readRecord()?.listings.first { SpotProof(installedIn: folder.appendingPathComponent($0.folder, isDirectory: true))?.isUpdate(of: release, by: account) == true }
    }

    @discardableResult
    public func refresh(network: StoreNetwork, now: Date, force: Bool = false, within limit: TimeInterval = checkEvery) async throws -> Bool {
        try FileManager.default.createDirectory(at: lockURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let lock = open(lockURL.path, O_RDWR | O_CREAT | O_CLOEXEC, 0o644)
        guard lock >= 0 else { throw CocoaError(.fileWriteNoPermission, userInfo: [NSFilePathErrorKey: lockURL.path]) }
        defer { close(lock) }
        while flock(lock, LOCK_EX | LOCK_NB) != 0 { try await Task.sleep(for: Self.lockPause) }
        let record = readRecord()
        if !force, holdsCopy(), let record, abs(now.timeIntervalSince(record.checked)) < limit { return false }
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
        try await KeptFolder(url: folder).replace { kept, _ in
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
                listings.append(StoreListing(folder: name, event: release.id))
            }
            return listings
        }
    }
}
