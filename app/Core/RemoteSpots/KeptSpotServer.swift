import Foundation

public struct KeptSpotServer: Hashable, Sendable {
    static let table = "servers"

    public let host: AuthorizedHost
    public let authorizes: Bool

    init(host: AuthorizedHost, authorizes: Bool) {
        self.host = host
        self.authorizes = authorizes
    }

    init?(_ table: ConfigDocument.Table) {
        guard case .string(let text)? = table["host"], let host = AuthorizedHost(text: text) else { return nil }
        self.init(host: host, authorizes: table["authorize"] == .boolean(true))
    }

    var table: ConfigDocument.Table {
        ConfigDocument.Table(Self.table, [("host", .string(host.text)), ("authorize", authorizes ? .boolean(true) : nil)])
    }

    var text: String {
        "item=\(host.text)\n" + (authorizes ? "authorize=true\n" : "")
    }
}
