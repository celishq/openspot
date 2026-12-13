import Foundation

public struct RelayCopy: Sendable {
    struct Record: Codable, Equatable {
        let blossom: String
        let listings: [StoreListing]
        let checked: Date
    }

    public static let checkEvery: TimeInterval = 600
    public static let checkOnOpen: TimeInterval = 30
    static let lockPause: Duration = .milliseconds(20)

    let relay: URL
    let blossom: URL
    let folder: URL

    private var recordURL: URL {
        folder.deletingLastPathComponent().appendingPathComponent(".\(folder.lastPathComponent).json")
    }

    private var lockURL: URL {
        folder.deletingLastPathComponent().appendingPathComponent(".\(folder.lastPathComponent).lock")
    }

    func readRecord() -> Record? {
        (try? Data(contentsOf: recordURL)).flatMap { try? JSONDecoder().decode(Record.self, from: $0) }
    }

    func read() -> Record? {
        holdsFolder() ? readRecord() : nil
    }

    private func holdsFolder() -> Bool {
        var isFolder: ObjCBool = false
        return FileManager.default.fileExists(atPath: folder.path, isDirectory: &isFolder) && isFolder.boolValue
    }

    func holds() -> Bool {
        read() != nil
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

    func refresh(network: StoreNetwork, now: Date, within limit: TimeInterval = checkEvery) async throws {
        try FileManager.default.createDirectory(at: lockURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let lock = open(lockURL.path, O_RDWR | O_CREAT | O_CLOEXEC, 0o644)
        guard lock >= 0 else { throw CocoaError(.fileWriteNoPermission, userInfo: [NSFilePathErrorKey: lockURL.path]) }
        defer { close(lock) }
        while flock(lock, LOCK_EX | LOCK_NB) != 0 { try await Task.sleep(for: Self.lockPause) }
        let record = readRecord()
        if let record, holdsFolder(), abs(now.timeIntervalSince(record.checked)) < limit { return }
        let events = try await network.relay(relay).events(RelayFilter(kinds: [StoreRelease.kind]), signedIn: nil)
        let releases = Self.newest(events.compactMap { try? StoreRelease(event: $0) })
        let listings = try await keep(releases, from: network.blobs(blossom), over: record)
        let next = Record(blossom: blossom.absoluteString, listings: listings, checked: now)
        try JSONEncoder().encode(next).write(to: recordURL, options: .atomic)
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
