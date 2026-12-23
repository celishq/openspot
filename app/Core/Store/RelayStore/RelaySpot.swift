import Foundation

struct RelaySpot: Equatable {
    let store: RelayStore
    let listing: StoreListing

    var source: SpotSource {
        .relay(event: listing.event, store: store.relay.absoluteString)
    }

    var folder: URL {
        store.folder.appendingPathComponent(listing.folder, isDirectory: true)
    }

    func find() -> URL? {
        var isFolder: ObjCBool = false
        return FileManager.default.fileExists(atPath: folder.path, isDirectory: &isFolder) && isFolder.boolValue ? folder : nil
    }

    func readRevision() -> SpotRevision? {
        SpotProof(installedIn: folder).map { SpotRevision(of: $0.last) }
    }

    func fetch(network: StoreNetwork?) async throws {
        guard let network else { throw ServerFault.noNetwork }
        try await store.copy.get(listing.folder, network: network)
    }
}
