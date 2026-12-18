import Foundation

public struct Server: Equatable, Hashable, Sendable {
    private struct Refusal: Decodable {
        let error: String
    }

    static let spotsPath = "spots"

    public let url: URL

    init?(url: URL) {
        guard let host = url.host(), !host.isEmpty, url.user() == nil, url.password() == nil else { return nil }
        self.url = url
        let scheme = url.scheme?.lowercased()
        guard scheme == "https" || scheme == "http" && OpenspotServers.isLocal(self.host) else { return nil }
    }

    init?(text: String) {
        let written = text.contains("://") ? text : (OpenspotServers.isLocal(text.split(separator: "/").first.map(String.init) ?? "") ? "http://" : "https://") + text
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

    func answer(_ path: String, method: String, headers: [String: String] = [:], body: String? = nil, through fetch: Fetch, in session: URLSession, limit: Int = Fetch.byteLimit, authorize: Authorization? = nil) async -> (sent: URL, answer: FetchAnswer) {
        let declared = url.appendingPathComponent(path)
        let sent = fetch.servers.reached(declared)
        return (sent, await fetch.answer(sent.absoluteString, method: method, headers: headers, body: body, in: session, limit: limit, authorize: authorize, declared: declared))
    }

    func read(_ path: String, through fetch: Fetch, signingTo hosts: Set<AuthorizedHost>, as account: AccountStore?) async throws -> String {
        let session = fetch.session()
        defer { session.finishTasksAndInvalidate() }
        switch await answer(path, method: "GET", through: fetch, in: session, authorize: Authorization(reading: self, unasked: hosts, account: account)).answer {
        case .answered(200, _, _, let body): return body
        case .answered(let status, _, _, let body): throw SpotError.failed(1, refusal(status: status, body: body))
        case .failed(_, let why): throw SpotError.failed(1, why)
        }
    }
}
