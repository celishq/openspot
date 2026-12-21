import Foundation

struct Authorization: Sendable {
    enum Reach: Sendable {
        case hosts(Set<AuthorizedHost>, spot: String)
        case anyHost
    }

    static let header = "Authorization"

    let reach: Reach
    let isLocal: @Sendable () -> Bool
    let key: @Sendable () async throws -> AccountKey?

    init(reach: Reach, local: Bool, key: @escaping @Sendable () async throws -> AccountKey?) {
        self.init(reach: reach, isLocal: { local }, key: key)
    }

    private init(reach: Reach, isLocal: @escaping @Sendable () -> Bool, key: @escaping @Sendable () async throws -> AccountKey?) {
        self.reach = reach
        self.isLocal = isLocal
        self.key = key
    }

    init(caller: Spot?, account: Account?, servers: ServerChoice) {
        let reach = caller.map { Reach.hosts(Set($0.authorizedHosts.keys), spot: $0.name) } ?? .anyHost
        self.init(reach: reach, isLocal: { servers.servers.hasLocalAPI }) { try account?.signInKey() }
    }

    static func reading(_ hosts: Set<AuthorizedHost>, as account: AccountStore?) -> Authorization {
        Authorization(reach: .hosts(hosts, spot: "Openspot"), local: true) { try account?.key() }
    }

    func covers(_ host: AuthorizedHost) -> Bool {
        guard case .hosts(let hosts, _) = reach else { return true }
        return hosts.contains(host)
    }

    func reaching(_ server: Server) async -> Authorization? {
        guard let host = AuthorizedHost(text: server.host), covers(host), let key = try? await key() else { return nil }
        return Authorization(reach: .anyHost, isLocal: isLocal) { key }
    }

    func header(to url: URL, declared: URL? = nil, method: String, body: Data?) async throws -> String {
        let declared = declared ?? url
        guard let host = AuthorizedHost(url: declared, local: isLocal()) else { throw AuthorizationRefusal.notHttps(declared.absoluteString) }
        if case .hosts(let hosts, let spot) = reach, !hosts.contains(host) { throw AuthorizationRefusal.undeclared(host, spot: spot) }
        guard let key = try await key() else { throw AuthorizationRefusal.noAccount(host) }
        return try RequestAuthorization(key: key).header(of: url, method: method, body: body)
    }
}
