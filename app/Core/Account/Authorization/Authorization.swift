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

    init(caller: Spot?, account: Account?, installed: Set<AuthorizedHost> = []) {
        let local = OpenspotServers.of() == .local
        if let caller {
            self.init(reach: .hosts(Set(caller.authorizedHosts.keys), spot: caller.name), local: local) { _ in try account?.signInKey() }
        } else {
            self.init(reach: .anyHost, local: local) { host in
                installed.contains(host) ? try account?.signInKey() : try await account?.signing(to: "authorize as you to \(host.text)")
            }
        }
    }

    init?(reading account: AccountStore) {
        guard let key = try? account.key() else { return nil }
        self.init(reach: .anyHost, local: true) { _ in key }
    }

    func header(to url: URL, declared: URL? = nil, method: String, body: Data?) async throws -> String {
        let declared = declared ?? url
        guard let host = AuthorizedHost(url: declared, local: local) else { throw AuthorizationRefusal.notHttps(declared.absoluteString) }
        if case .hosts(let hosts, let spot) = reach, !hosts.contains(host) { throw AuthorizationRefusal.undeclared(host, spot: spot) }
        guard let key = try await key(host) else { throw AuthorizationRefusal.noAccount(host) }
        return try RequestAuthorization(key: key).header(of: url, method: method, body: body)
    }
}
