import Foundation

public struct StoreAddress: Hashable, Sendable {
    public let relay: String
    public let blossom: String

    public init(relay: String, blossom: String) {
        self.relay = relay
        self.blossom = blossom
    }

    public init?(text: String) {
        let words = text.split(whereSeparator: \.isWhitespace).map(String.init)
        guard words.count == 2, Self.isURL(words[0], schemes: ["ws", "wss"]), Self.isURL(words[1], schemes: ["http", "https"]) else { return nil }
        self.init(relay: words[0], blossom: words[1])
    }

    public var text: String {
        "\(relay) \(blossom)"
    }

    func table(isDefault: Bool) -> ConfigDocument.Table {
        ConfigDocument.Table("stores", [("relay", .string(relay)), ("blossom", .string(blossom)), ("default", isDefault ? .boolean(true) : nil)])
    }

    private static func isURL(_ text: String, schemes: Set<String>) -> Bool {
        guard let url = URL(string: text), let scheme = url.scheme?.lowercased(), url.host() != nil else { return false }
        return schemes.contains(scheme)
    }
}
