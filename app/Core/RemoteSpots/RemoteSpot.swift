import Foundation

public struct RemoteSpot: Equatable, Hashable, Sendable {
    struct Reply: Sendable {
        let sent: URL
        let outcome: String?
        let body: Result<String, SpotError>
    }

    public let server: Server
    public let id: String

    init?(url: URL) {
        let parts = url.pathComponents
        guard parts.count >= 3, parts[parts.count - 2] == Server.spotsPath, url.pathExtension.isEmpty else { return nil }
        guard let server = Server(url: url.deletingLastPathComponent().deletingLastPathComponent()) else { return nil }
        self.server = server
        id = url.lastPathComponent
    }

    init?(text: String) throws {
        guard text.contains("://") else { return nil }
        guard let url = URL(string: text), let spot = Self(url: url) else {
            throw SpotError.fault("\(Manifest.fileName): \(Manifest.mainKey) takes an https address, or http on localhost, such as main = \"https://example.com/spots/cities\", and got \(text).")
        }
        self = spot
    }

    public var url: URL {
        server.url.appendingPathComponent(Server.spotsPath).appendingPathComponent(id)
    }

    public var host: String {
        server.host
    }

    func authorization(for spot: Spot, account: Account?, servers: ServerChoice) -> Authorization? {
        let authorization = Authorization(caller: spot, account: account, servers: servers)
        return AuthorizedHost(text: host).map(authorization.covers) == true ? authorization : nil
    }

    func answer(_ path: String = "", to body: String, through fetch: Fetch, in session: URLSession, limit: Int = Fetch.byteLimit, authorize: Authorization?, soon: (@Sendable (String) -> Void)? = nil) async -> Reply {
        let (sent, answer) = await server.answer("\(Server.spotsPath)/\(id)\(path)", method: "POST", headers: ["Content-Type": "text/plain; charset=utf-8"], body: body, through: fetch, in: session, limit: limit, authorize: authorize, soon: soon)
        return switch answer {
        case .answered(200, _, _, let text): Reply(sent: sent, outcome: "200", body: .success(text))
        case .answered(let status, _, _, let text): Reply(sent: sent, outcome: "\(status)", body: .failure(.failed(1, server.refusal(status: status, body: text))))
        case .failed(.noAccount, let why), .failed(.refused, let why): Reply(sent: sent, outcome: nil, body: .failure(.failed(1, why)))
        case .failed(_, let why): Reply(sent: sent, outcome: why, body: .failure(.failed(1, why)))
        }
    }

    func manifestText(through fetch: Fetch, authorize: Authorization?) async throws -> String {
        try await server.read("\(Server.spotsPath)/\(id)/\(Manifest.fileName)", through: fetch, authorize: authorize)
    }

    func write(as name: String, titled title: String?, in work: URL, through fetch: Fetch, authorize: Authorization?) async throws {
        let text = try Manifest.text(try await manifestText(through: fetch, authorize: authorize), of: self, title: title)
        let spot = work.appendingPathComponent(name, isDirectory: true)
        try FileManager.default.createDirectory(at: spot, withIntermediateDirectories: true)
        try text.write(to: spot.appendingPathComponent(Manifest.fileName), atomically: true, encoding: .utf8)
    }

    public var deed: String {
        "Runs on \(host)"
    }
}
