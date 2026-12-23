import Foundation

public struct Channel: Equatable, Identifiable, Sendable {
    public static let shortestKeep = 60
    public static let longestKeep = 604_800
    public static let usualKeep = 86_400
    public static let mailLog = "Cloudflare, which delivers it, logs its sender, its address and its subject for about 30 days."
    private static let cardKind = 30078
    private static let cardName = "openspot.channel"
    private static let vanishKind = 62
    private static let takenKind = 5

    let key: AccountKey
    public let name: String
    public let server: String
    public let keep: Int

    init(key: AccountKey, name: String, server: String, keep: Int = Channel.usualKeep) {
        self.key = key
        self.name = name
        self.server = server
        self.keep = keep
    }

    public var id: String {
        ZBase32.encode(Data(hex: key.publicKey) ?? Data())
    }

    public var webAddress: String {
        "\(server)/channels/\(id)"
    }

    public func mailAddress(at door: String) -> String {
        door.replacing("@", with: "+\(id)@", maxReplacements: 1)
    }

    static func isAddress(_ text: String) -> Bool {
        text.count == 52 && text.allSatisfy(ZBase32.alphabet.contains)
    }

    public var command: String {
        "curl -d 'Hello' \(webAddress)"
    }

    var block: String {
        TextBlock(fields: [("item", id), ("title", name), ("web", webAddress), ("keep", String(keep))].map { TextBlock.Field(key: $0, value: $1) }).text
    }

    var relay: URL? {
        guard var parts = URLComponents(string: webAddress) else { return nil }
        parts.scheme = parts.scheme == "http" ? "ws" : "wss"
        return parts.url
    }

    var filter: RelayFilter {
        RelayFilter(kinds: [Gift.kind], tags: ["p": [key.publicKey]])
    }

    func with(name: String? = nil, keep: Int? = nil) -> Channel {
        Channel(key: key, name: name ?? self.name, server: server, keep: keep ?? self.keep)
    }

    func card(at date: Date = Date()) throws -> NostrEvent {
        try NostrEvent.sign(kind: Self.cardKind, tags: [["d", Self.cardName], ["keep", String(keep)]], content: "", by: key, at: date)
    }

    func taken(_ version: String, at date: Date = Date()) throws -> NostrEvent {
        try NostrEvent.sign(kind: Self.takenKind, tags: [["e", version]], content: "", by: key, at: date)
    }

    func vanish(at date: Date = Date()) throws -> NostrEvent {
        try NostrEvent.sign(kind: Self.vanishKind, tags: [["relay", server]], content: "", by: key, at: date)
    }
}
