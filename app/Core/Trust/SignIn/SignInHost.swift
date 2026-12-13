import Foundation

public struct SignInHost: Hashable, Comparable, Sendable {
    public let text: String

    init?(text: String) {
        let text = text.lowercased()
        guard text.range(of: #"^[a-z0-9-]+(\.[a-z0-9-]+)+(:[0-9]+)?$"#, options: .regularExpression) != nil else { return nil }
        self.text = text
    }

    init?(url: URL) {
        guard url.scheme?.lowercased() == "https", let host = url.host() else { return nil }
        self.init(text: url.port.map { "\(host):\($0)" } ?? host)
    }

    public var deed: String {
        "Signs in to \(text) as you"
    }

    var addition: String {
        "sign-in to \(text)"
    }

    public static func < (one: SignInHost, other: SignInHost) -> Bool {
        one.text < other.text
    }
}
