import Foundation

public struct RelayCopy: Sendable {
    struct Record: Codable, Equatable {
        let relay: String
        let blossom: String
        let listings: [StoreListing]
        let checked: Date
    }

    public static let checkEvery: TimeInterval = 600
    public static let checkOnOpen: TimeInterval = 30

    let relay: URL
    let blossom: URL
    let folder: URL

    private var recordURL: URL {
        folder.deletingLastPathComponent().appendingPathComponent(".\(folder.lastPathComponent).json")
    }

    func readRecord() -> Record? {
        (try? Data(contentsOf: recordURL)).flatMap { try? JSONDecoder().decode(Record.self, from: $0) }.flatMap { $0.relay == relay.absoluteString ? $0 : nil }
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
        try await FileLock(beside: folder, namesItself: true).hold { try await renew(network: network, now: now, within: limit) }
    }

    private func renew(network: StoreNetwork, now: Date, within limit: TimeInterval) async throws {
        let record = readRecord()
        if let record, holdsFolder(), abs(now.timeIntervalSince(record.checked)) < limit { return }
        let events = try await network.relay(relay).events(RelayFilter(kinds: [StoreRelease.kind]), signedIn: nil)
        let releases = SpotListing.newest(events.compactMap { try? StoreRelease(event: $0) }).values.sorted {
            ($0.last.spot, $0.proof.owner.id) < ($1.last.spot, $1.proof.owner.id)
        }
        let listings = try await keep(releases, from: network.blobs(blossom), over: record)
        let next = Record(relay: relay.absoluteString, blossom: blossom.absoluteString, listings: listings, checked: now)
        try JSONEncoder().encode(next).write(to: recordURL, options: .atomic)
    }

    private func readListings(of record: Record?) -> [SpotListing: StoreListing] {
        let found = (record?.listings ?? []).compactMap { listing in
            SpotProof(installedIn: folder.appendingPathComponent(listing.folder, isDirectory: true)).map { (SpotListing($0), listing) }
        }
        return Dictionary(found) { first, _ in first }
    }

    private func keep(_ releases: [StoreRelease], from server: BlobServer, over record: Record?) async throws -> [StoreListing] {
        try await KeptFolder(url: folder).replace { kept, _ in
            let before = readListings(of: record)
            let listed = Set(releases.map { SpotListing($0) })
            var taken = Set(before.filter { listed.contains($0.key) }.values.map { SpotID(path: $0.folder).name })
            var listings: [StoreListing] = []
            for release in releases {
                let own = before[SpotListing(release)]
                if let own, own.event == release.id, Self.holdsPrograms(of: release, in: folder.appendingPathComponent(own.folder)) {
                    try FileManager.default.copyItem(at: folder.appendingPathComponent(own.folder), to: kept.appendingPathComponent(own.folder))
                    listings.append(own)
                    continue
                }
                let stem = SpotID(release.last.spot).name
                let name = own?.folder ?? SpotID(taken.contains(stem) ? SpotID.free(after: stem, isTaken: taken.contains) : stem).folderName
                taken.insert(SpotID(path: name).name)
                try await Self.writeCard(of: release, to: kept.appendingPathComponent(name, isDirectory: true), from: server)
                listings.append(StoreListing(folder: name, event: release.id))
            }
            return listings
        }
    }
}
