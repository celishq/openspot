import Foundation

public struct ListedServer: Hashable, Sendable {
    static let table = "openspot-servers"

    public let address: String
    public let offer: ServerOffer

    public init(address: String, offer: ServerOffer) {
        self.address = address
        self.offer = offer
    }

    public static let production = ListedServer(address: "openspot.sh", offer: ServerOffer(store: StoreAddress(relay: "wss://relay.openspot.sh", blossom: "https://blossom.openspot.sh"), handles: "openspot.sh", api: "https://api.openspot.sh"))
    public static let local = ListedServer(address: "localhost:8789", offer: ServerOffer(store: StoreAddress(relay: "ws://localhost:8787", blossom: "http://localhost:8788"), handles: "localhost:8789", api: "http://localhost:8792"))

    init?(_ table: ConfigDocument.Table) {
        guard case .string(let text)? = table["address"], let address = ServerAddress(text) else { return nil }
        self.init(address: address.text, offer: ServerOffer(table))
    }

    func table(isChosen: Bool) -> ConfigDocument.Table {
        ConfigDocument.Table(Self.table, [("address", .string(address))] + offer.entries + [("chosen", isChosen ? .boolean(true) : nil)])
    }

}
