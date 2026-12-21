import Foundation

public struct ServerOffer: Hashable, Sendable {
    private struct File: Decodable {
        struct Store: Decodable {
            let relay: String?
            let blossom: String?
        }

        let store: Store?
        let handles: String?
        let api: String?
    }

    public let store: StoreAddress?
    public let handles: String?
    public let api: String?

    public init(store: StoreAddress? = nil, handles: String? = nil, api: String? = nil) {
        self.store = store
        self.handles = handles
        self.api = api
    }

    init(relay: String?, blossom: String?, handles: String?, api: String?) {
        let relay = relay.flatMap(OpenspotServer.relay.normalized)
        let blossom = blossom.flatMap(OpenspotServer.blossom.normalized)
        self.init(store: relay.flatMap { relay in blossom.map { StoreAddress(relay: relay, blossom: $0) } }, handles: handles.flatMap(OpenspotServer.registry.normalized), api: api.flatMap(OpenspotServer.api.normalized))
    }

    init(servers: OpenspotServers) {
        self.init(store: servers.store, handles: servers.registry, api: servers.api)
    }

    init?(file: Data) {
        guard let file = try? JSONDecoder().decode(File.self, from: file) else { return nil }
        self.init(relay: file.store?.relay, blossom: file.store?.blossom, handles: file.handles, api: file.api)
    }

    public var parts: [String] {
        [store.map { _ in "Store" }, handles.map { _ in "Handles" }, api.map { _ in "Alerts" }].compactMap(\.self)
    }

    public static let allParts = ["Store", "Handles", "Alerts"]
}
