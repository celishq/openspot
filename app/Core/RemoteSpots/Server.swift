import Foundation

public struct Server: Equatable, Hashable, Sendable {
    private struct Refusal: Decodable {
        let error: String
    }

    static let localHost = "localhost"
    static let spotsPath = "spots"

    public let url: URL

    init?(url: URL) {
        guard let host = url.host(), !host.isEmpty, url.user() == nil, url.password() == nil else { return nil }
        let scheme = url.scheme?.lowercased()
        guard scheme == "https" || scheme == "http" && host == Self.localHost else { return nil }
        self.url = url
    }

    init?(text: String) {
        let written = text.contains("://") ? text : (text.split(separator: "/").first?.split(separator: ":").first == Substring(Self.localHost) ? "http://" : "https://") + text
        guard let url = URL(string: written.hasSuffix("/") ? String(written.dropLast()) : written) else { return nil }
        self.init(url: url)
    }

    public var host: String {
        let host = url.host() ?? ""
        return url.port.map { "\(host):\($0)" } ?? host
    }

    func spot(_ id: String) -> RemoteSpot? {
        RemoteSpot(url: url.appendingPathComponent(Self.spotsPath).appendingPathComponent(id))
    }

    func refusal(status: Int, body: String) -> String {
        let why = (try? JSONDecoder().decode(Refusal.self, from: Data(body.utf8)))?.error ?? ""
        return why.isEmpty ? "\(host) answered \(status)." : why
    }

    func read(_ path: String, through fetch: Fetch) async throws -> String {
        let session = fetch.session()
        defer { session.finishTasksAndInvalidate() }
        switch await fetch.answer(url.appendingPathComponent(path).absoluteString, method: "GET", headers: [:], body: nil, in: session) {
        case .answered(200, _, _, let body): return body
        case .answered(let status, _, _, let body): throw SpotError.failed(1, refusal(status: status, body: body))
        case .failed(_, let why): throw SpotError.failed(1, why)
        }
    }
}
