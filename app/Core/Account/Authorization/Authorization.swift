import Foundation

struct Authorization: Sendable {
    enum Reach: Sendable {
        case hosts(Set<AuthorizedHost>, spot: String)
        case anyHost
    }

    static let header = "Authorization"

    let reach: Reach
    let isLocal: @Sendable () -> Bool
    let signature: @Sendable () async throws -> RequestAuthorization?

    init(reach: Reach, local: Bool, signature: @escaping @Sendable () async throws -> RequestAuthorization?) {
        self.init(reach: reach, isLocal: { local }, signature: signature)
    }

    private init(reach: Reach, isLocal: @escaping @Sendable () -> Bool, signature: @escaping @Sendable () async throws -> RequestAuthorization?) {
        self.reach = reach
        self.isLocal = isLocal
        self.signature = signature
    }

    init(caller: Spot?, account: Account?, servers: ServerChoice) {
        let reach = caller.map { Reach.hosts(Set($0.authorizedHosts.keys), spot: $0.name) } ?? .anyHost
        self.init(reach: reach, isLocal: { servers.hasLocalAPI }) { try account?.signature() }
    }

    static func reading(_ hosts: Set<AuthorizedHost>, as account: AccountStore?) -> Authorization {
        Authorization(reach: .hosts(hosts, spot: "Openspot"), local: true) { try account?.record().map { RequestAuthorization($0) } }
    }

    func covers(_ host: AuthorizedHost) -> Bool {
        guard case .hosts(let hosts, _) = reach else { return true }
        return hosts.contains(host)
    }

    func reaching(_ server: Server) async -> Authorization? {
        guard let host = AuthorizedHost(text: server.host), covers(host), let signature = try? await signature() else { return nil }
        return Authorization(reach: .anyHost, isLocal: isLocal) { signature }
    }

    func header(to url: URL, declared: URL? = nil, method: String, body: Data?) async throws -> String {
        let declared = declared ?? url
        guard let host = AuthorizedHost(url: declared, local: isLocal()) else { throw AuthorizationRefusal.notHttps(declared.absoluteString) }
        if case .hosts(let hosts, let spot) = reach, !hosts.contains(host) { throw AuthorizationRefusal.undeclared(host, spot: spot) }
        guard let signature = try await signature() else { throw AuthorizationRefusal.noAccount(host) }
        return try signature.header(of: url, method: method, body: body)
    }
}
