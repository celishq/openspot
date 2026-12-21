import Foundation

public struct ServerAddress: Hashable, Sendable {
    public let text: String

    public init?(_ typed: String) {
        let trimmed = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let server = Server(text: trimmed), server.url.path().isEmpty, server.url.query() == nil else { return nil }
        text = server.host.lowercased()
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
        (OpenspotServers.isLocal(host) ? local : remote) + "://"
    }
}
