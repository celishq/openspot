import Foundation

public struct ListedServer: Hashable, Sendable {
    static let table = "openspot-servers"

    public let address: String
    public let offer: ServerOffer

    public init(address: String, offer: ServerOffer) {
        self.address = address
        self.offer = offer
    }

    public static let production = ListedServer(address: "openspot.sh", offer: ServerOffer(servers: .production))
    public static let local = ListedServer(address: "localhost:8789", offer: ServerOffer(servers: .local))

    init?(_ table: ConfigDocument.Table) {
        guard case .string(let text)? = table["address"], let address = ServerAddress(text) else { return nil }
        let value = { (key: String) -> String? in if case .string(let text)? = table[key] { text } else { nil } }
        self.init(address: address.text, offer: ServerOffer(relay: value("relay"), blossom: value("blossom"), handles: value("handles"), api: value("api")))
    }

    func table(isChosen: Bool) -> ConfigDocument.Table {
        ConfigDocument.Table(Self.table, [
            ("address", .string(address)),
            ("relay", offer.store.map { .string($0.relay) }),
            ("blossom", offer.store.map { .string($0.blossom) }),
            ("handles", offer.handles.map(ConfigDocument.Value.string)),
            ("api", offer.api.map(ConfigDocument.Value.string)),
            ("chosen", isChosen ? .boolean(true) : nil)
        ])
    }

    static func builtIn(build: OpenspotServers, devState: String?) -> [ListedServer] {
        guard [OpenspotServers.production, .local].contains(build) else {
            return [ListedServer(address: ServerAddress(build.registry)?.text ?? URL(string: build.api)?.host() ?? production.address, offer: ServerOffer(servers: build))]
        }
        return [production] + (!(devState ?? "").isEmpty || build == .local ? [local] : [])
    }
}
