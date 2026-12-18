import Foundation

struct SignInPolicy: Sendable {
    enum Reach: Sendable {
        case hosts(Set<SignInHost>, spot: String)
        case anyHost
    }

    static let header = "Authorization"

    let reach: Reach
    let local: Bool
    let key: @Sendable (SignInHost) async throws -> AccountKey?

    init(reach: Reach, local: Bool, key: @escaping @Sendable (SignInHost) async throws -> AccountKey?) {
        self.reach = reach
        self.local = local
        self.key = key
    }

    init(caller: Spot?, account: Account?, installed: Set<SignInHost> = []) {
        let local = OpenspotServers.of() == .local
        if let caller {
            self.init(reach: .hosts(Set(caller.signInHosts.keys), spot: caller.name), local: local) { _ in try account?.signInKey() }
        } else {
            self.init(reach: .anyHost, local: local) { host in
                installed.contains(host) ? try account?.signInKey() : try await account?.signing(to: "authorize as you to \(host.text)")
            }
        }
    }

    func header(to url: URL, method: String, body: Data?) async throws -> String {
        guard let host = SignInHost(url: url, local: local) else { throw SignInRefusal.notHttps(url.absoluteString) }
        if case .hosts(let hosts, let spot) = reach, !hosts.contains(host) { throw SignInRefusal.undeclared(host, spot: spot) }
        guard let key = try await key(host) else { throw SignInRefusal.noAccount(host) }
        return try RequestSignIn(key: key).header(of: url, method: method, body: body)
    }
}
