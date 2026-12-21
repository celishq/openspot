import Foundation

public struct ServerAddress: Hashable, Sendable {
    public let text: String

    public init?(_ typed: String) {
        let trimmed = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let url = Self.url(of: trimmed), url.path().isEmpty, url.query() == nil, let address = ServerAddress(url: url) else { return nil }
        self = address
    }

    init?(url: URL) {
        guard let host = url.host(), !host.isEmpty, url.user() == nil, url.password() == nil else { return nil }
        let text = url.port.map { "\(host):\($0)" } ?? host
        let scheme = url.scheme?.lowercased()
        guard scheme == "https" || scheme == "http" && Self.isLocal(text) else { return nil }
        self.text = text.lowercased()
    }

    static func url(of text: String) -> URL? {
        let written = text.contains("://") ? text : scheme(of: text.split(separator: "/").first.map(String.init) ?? "", local: "http", remote: "https") + text
        return URL(string: written.hasSuffix("/") ? String(written.dropLast()) : written)
    }

    static func isLocal(_ host: String) -> Bool {
        let parts = host.split(separator: ":", omittingEmptySubsequences: false)
        return parts.count == 2 && parts[0] == "localhost" && !parts[1].isEmpty && parts[1].allSatisfy { $0.isASCII && $0.isNumber }
    }

    public var url: URL {
        URL(string: Self.scheme(of: text, local: "http", remote: "https") + text) ?? URL(fileURLWithPath: "/")
    }

    var file: URL {
        url.appending(path: ".well-known/openspot.json")
    }

    static func web(_ text: String) -> String? {
        written(text, schemes: ["http", "https"], local: "http", remote: "https")
    }

    static func relay(_ text: String) -> String? {
        written(text, schemes: ["ws", "wss"], local: "ws", remote: "wss")
    }

    static func domain(_ text: String) -> String? {
        var domain = text.trimmingCharacters(in: .whitespaces).lowercased()
        for scheme in ["https://", "http://"] where domain.hasPrefix(scheme) { domain.removeFirst(scheme.count) }
        while domain.hasSuffix("/") { domain.removeLast() }
        return AccountHandle.isDomain(domain) ? domain : nil
    }

    private static func written(_ text: String, schemes: Set<String>, local: String, remote: String) -> String? {
        var written = text.trimmingCharacters(in: .whitespaces)
        while written.hasSuffix("/") { written.removeLast() }
        if !written.contains("://") { written = scheme(of: written.split(separator: "/").first.map(String.init) ?? "", local: local, remote: remote) + written }
        return StoreAddress.isURL(written, schemes: schemes) ? written : nil
    }

    private static func scheme(of host: String, local: String, remote: String) -> String {
        (isLocal(host) ? local : remote) + "://"
    }
}
