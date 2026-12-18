import Foundation

public struct AuthorizedHost: Hashable, Comparable, Sendable {
    public let text: String

    init?(text: String) {
        let text = text.lowercased()
        guard OpenspotServers.isLocal(text) || text.range(of: #"^[a-z0-9-]+(\.[a-z0-9-]+)+(:[0-9]+)?$"#, options: .regularExpression) != nil else { return nil }
        self.text = text
    }

    init?(url: URL, local: Bool) {
        guard let server = Server(url: url), local || url.scheme?.lowercased() == "https" else { return nil }
        self.init(text: server.host)
    }

    public var deed: String {
        "Authorizes as you to \(text)"
    }

    var addition: String {
        "authorize to \(text)"
    }

    public static func < (one: AuthorizedHost, other: AuthorizedHost) -> Bool {
        one.text < other.text
    }
}
