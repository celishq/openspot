import Foundation

public struct SignInHost: Hashable, Comparable, Sendable {
    public let text: String

    init?(text: String) {
        let text = text.lowercased()
        guard OpenspotServers.isLocal(text) || text.range(of: #"^[a-z0-9-]+(\.[a-z0-9-]+)+(:[0-9]+)?$"#, options: .regularExpression) != nil else { return nil }
        self.text = text
    }

    init?(url: URL, local: Bool) {
        let scheme = url.scheme?.lowercased()
        guard let host = url.host(), scheme == "https" || local && scheme == "http" && host == Server.localHost else { return nil }
        self.init(text: url.port.map { "\(host):\($0)" } ?? host)
    }

    public var deed: String {
        "Authorizes as you to \(text)"
    }

    var addition: String {
        "authorize to \(text)"
    }

    public static func < (one: SignInHost, other: SignInHost) -> Bool {
        one.text < other.text
    }
}
