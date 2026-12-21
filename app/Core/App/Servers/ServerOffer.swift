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
        self.init(store: relay.flatMap { relay in blossom.map { StoreAddress(relay: relay, blossom: $0) } }, handles: handles.flatMap(OpenspotServer.handles.normalized), api: api.flatMap(OpenspotServer.api.normalized))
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

    public static let production = ServerOffer(store: StoreAddress(relay: "wss://relay.openspot.sh", blossom: "https://blossom.openspot.sh"), handles: "openspot.sh", api: "https://api.openspot.sh")
    public static let local = ServerOffer(store: StoreAddress(relay: "ws://localhost:8787", blossom: "http://localhost:8788"), handles: "localhost:8789", api: "http://localhost:8792")

    public static func of(
        devState: String? = Bundle.main.object(forInfoDictionaryKey: "OpenspotDevState") as? String,
        choice: String? = Bundle.main.object(forInfoDictionaryKey: "OpenspotServers") as? String
    ) -> ServerOffer {
        switch choice {
        case "production": production
        case "local": local
        default: (devState ?? "").isEmpty ? production : local
        }
    }

    public func chosen(in config: Config, environment: [String: String] = [:]) -> ServerOffer {
        ServerList.read(config, builtIn: ListedServer.builtIn(build: self, devState: nil), build: self).offer(build: self, environment: environment)
    }

    public func filled(by build: ServerOffer) -> ServerOffer {
        ServerOffer(store: store ?? build.store, handles: handles ?? build.handles, api: api ?? build.api)
    }

    var hasLocalAPI: Bool {
        api.flatMap(URL.init(string:)).flatMap(Server.init(url:)).map { Self.isLocal($0.host) } ?? false
    }

    func reached(_ url: URL) -> URL {
        let address = url.absoluteString
        guard let api, let production = Self.production.api, address.hasPrefix(production + "/"), let reached = URL(string: api + address.dropFirst(production.count)) else { return url }
        return reached
    }

    static func isLocal(_ host: String) -> Bool {
        let parts = host.split(separator: ":", omittingEmptySubsequences: false)
        return parts.count == 2 && parts[0] == "localhost" && !parts[1].isEmpty && parts[1].allSatisfy { $0.isASCII && $0.isNumber }
    }

    public var parts: [String] {
        [store.map { _ in "Store" }, handles.map { _ in "Handles" }, api.map { _ in "Alerts" }].compactMap(\.self)
    }

    public static let allParts = ["Store", "Handles", "Alerts"]
}
