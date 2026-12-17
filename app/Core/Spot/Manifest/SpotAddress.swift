import Foundation

public struct SpotAddress: Equatable, Hashable, Sendable {
    static let localHost = "localhost"

    public let url: URL

    init?(text: String) {
        guard let url = URL(string: text), let host = url.host(), !host.isEmpty, url.user() == nil, url.password() == nil else { return nil }
        guard url.scheme == "https" || url.scheme == "http" && host == Self.localHost else { return nil }
        self.url = url
    }

    static func isWritten(_ main: String) -> Bool {
        main.contains("://")
    }

    public var host: String {
        let host = url.host() ?? ""
        return url.port.map { "\(host):\($0)" } ?? host
    }

    public var deed: String {
        "Runs on \(host)"
    }
}
