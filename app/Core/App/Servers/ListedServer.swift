import Foundation

public struct ListedServer: Hashable, Sendable {
    static let table = "openspot-servers"

    public let address: String
    public let offer: ServerOffer

    public init(address: String, offer: ServerOffer) {
        self.address = address
        self.offer = offer
    }

    public static let production = ListedServer(address: "openspot.sh", offer: .production)
    public static let local = ListedServer(address: "localhost:8789", offer: .local)

    init?(_ table: ConfigDocument.Table) {
        guard case .string(let text)? = table["address"], let address = ServerAddress(text) else { return nil }
        self.init(address: address.text, offer: ServerOffer(table))
    }

    func table(isChosen: Bool) -> ConfigDocument.Table {
        ConfigDocument.Table(Self.table, [("address", .string(address))] + offer.entries + [("chosen", isChosen ? .boolean(true) : nil)])
    }

    static func builtIn(build: ServerOffer, devState: String?) -> [ListedServer] {
        guard [ServerOffer.production, .local].contains(build) else {
            return [ListedServer(address: build.handles.flatMap(ServerAddress.init)?.text ?? build.api.flatMap(URL.init(string:))?.host() ?? production.address, offer: build)]
        }
        return [production] + (!(devState ?? "").isEmpty || build == .local ? [local] : [])
    }
}
