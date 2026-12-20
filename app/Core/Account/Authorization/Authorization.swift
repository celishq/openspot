import Foundation

struct Authorization: Sendable {
    enum Reach: Sendable {
        case hosts(Set<AuthorizedHost>, spot: String)
        case anyHost
    }

    static let header = "Authorization"

    let reach: Reach
    let local: Bool
    let key: @Sendable (AuthorizedHost) async throws -> AccountKey?

    init(reach: Reach, local: Bool, key: @escaping @Sendable (AuthorizedHost) async throws -> AccountKey?) {
        self.reach = reach
        self.local = local
        self.key = key
    }

    init(caller: Spot?, account: Account?) {
        let reach = caller.map { Reach.hosts(Set($0.authorizedHosts.keys), spot: $0.name) } ?? .anyHost
        self.init(reach: reach, local: OpenspotServers.of() == .local) { _ in try account?.signInKey() }
    }

    static func reading(_ hosts: Set<AuthorizedHost>, as account: AccountStore?) -> Authorization {
        Authorization(reach: .hosts(hosts, spot: "Openspot"), local: true) { _ in try account?.key() }
    }

    func covers(_ host: AuthorizedHost) -> Bool {
        guard case .hosts(let hosts, _) = reach else { return true }
        return hosts.contains(host)
    }

    func reaching(_ server: Server) async -> Authorization? {
        guard let host = AuthorizedHost(text: server.host), covers(host), let key = try? await key(host) else { return nil }
        return Authorization(reach: .anyHost, local: local) { _ in key }
    }

    static func unaskedHosts(of caller: Spot?, installed: Set<AuthorizedHost>) -> Set<AuthorizedHost> {
        caller.map { Set($0.authorizedHosts.keys) } ?? installed
    }

    func header(to url: URL, declared: URL? = nil, method: String, body: Data?) async throws -> String {
        let declared = declared ?? url
        guard let host = AuthorizedHost(url: declared, local: local) else { throw AuthorizationRefusal.notHttps(declared.absoluteString) }
        if case .hosts(let hosts, let spot) = reach, !hosts.contains(host) { throw AuthorizationRefusal.undeclared(host, spot: spot) }
        guard let key = try await key(host) else { throw AuthorizationRefusal.noAccount(host) }
        return try RequestAuthorization(key: key).header(of: url, method: method, body: body)
    }
}
