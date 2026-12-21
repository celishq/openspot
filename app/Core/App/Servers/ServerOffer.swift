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
        let relay = relay.flatMap(ServerPart.relay.normalized)
        let blossom = blossom.flatMap(ServerPart.blossom.normalized)
        self.init(store: relay.flatMap { relay in blossom.map { StoreAddress(relay: relay, blossom: $0) } }, handles: handles.flatMap(ServerPart.handles.normalized), api: api.flatMap(ServerPart.api.normalized))
    }

    init?(file: Data) {
        guard let file = try? JSONDecoder().decode(File.self, from: file) else { return nil }
        self.init(relay: file.store?.relay, blossom: file.store?.blossom, handles: file.handles, api: file.api)
    }

    init(_ table: ConfigDocument.Table) {
        let text = { (value: ConfigDocument.Value?) -> String? in if case .string(let text)? = value { text } else { nil } }
        let store = { (key: String) -> String? in if case .table(let store)? = table["store"] { text(store[key]) } else { nil } }
        self.init(relay: store("relay"), blossom: store("blossom"), handles: text(table["handles"]), api: text(table["api"]))
    }

    var entries: [(String, ConfigDocument.Value?)] {
        [
            ("store", store.map { .table(["relay": .string($0.relay), "blossom": .string($0.blossom)]) }),
            ("handles", handles.map(ConfigDocument.Value.string)),
            ("api", api.map(ConfigDocument.Value.string))
        ]
    }

    public func filled(by build: ServerOffer) -> ServerOffer {
        ServerOffer(store: store ?? build.store, handles: handles ?? build.handles, api: api ?? build.api)
    }

    static func isLocal(_ host: String) -> Bool {
        let parts = host.split(separator: ":", omittingEmptySubsequences: false)
        return parts.count == 2 && parts[0] == "localhost" && !parts[1].isEmpty && parts[1].allSatisfy { $0.isASCII && $0.isNumber }
    }

    public enum Service: String, CaseIterable, Sendable {
        case store = "Store"
        case handles = "Handles"
        case alerts = "Alerts"
    }

    public var services: [Service] {
        [store.map { _ in .store }, handles.map { _ in .handles }, api.map { _ in .alerts }].compactMap(\.self)
    }
}
