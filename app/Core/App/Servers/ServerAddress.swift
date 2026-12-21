import Foundation

public struct ServerAddress: Hashable, Sendable {
    public let text: String

    init?(url: URL) {
        guard let host = url.host(), !host.isEmpty, url.user() == nil, url.password() == nil else { return nil }
        let text = url.port.map { "\(host):\($0)" } ?? host
        let scheme = url.scheme?.lowercased()
        guard scheme == "https" || scheme == "http" && Self.isLocal(text) else { return nil }
        self.text = text.lowercased()
    }

    static func url(of text: String) -> URL? {
        let written = text.contains("://") ? text : (isLocal(text.split(separator: "/").first.map(String.init) ?? "") ? "http://" : "https://") + text
        return URL(string: written.hasSuffix("/") ? String(written.dropLast()) : written)
    }

    static func api(_ text: String) -> String? {
        guard let url = url(of: text.trimmingCharacters(in: .whitespaces)), url.query() == nil, ServerAddress(url: url) != nil else { return nil }
        return url.absoluteString
    }

    static func isLocal(_ host: String) -> Bool {
        let parts = host.split(separator: ":", omittingEmptySubsequences: false)
        return parts.count == 2 && parts[0] == "localhost" && !parts[1].isEmpty && parts[1].allSatisfy { $0.isASCII && $0.isNumber }
    }
}
