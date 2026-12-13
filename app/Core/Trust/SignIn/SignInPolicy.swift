import Foundation

struct SignInPolicy: Sendable {
    enum Reach: Sendable {
        case hosts(Set<SignInHost>)
        case anyHost
    }

    static let header = "Authorization"

    let reach: Reach
    let key: @Sendable (SignInHost) async throws -> AccountKey?

    init(reach: Reach, key: @escaping @Sendable (SignInHost) async throws -> AccountKey?) {
        self.reach = reach
        self.key = key
    }

    init(caller: Spot?, account: Account?) {
        if let caller {
            self.init(reach: .hosts(Set(caller.signInHosts.keys))) { _ in try account?.signInKey() }
        } else {
            self.init(reach: .anyHost) { host in try await account?.signing(to: "sign in to \(host.text) as you") }
        }
    }

    func header(to url: URL, method: String, body: Data?) async throws -> String? {
        guard let host = SignInHost(url: url), reaches(host) else { return nil }
        guard let key = try await key(host) else { throw SpotError.fault("Openspot has no account to sign in to \(host.text) with. Make one in Settings.") }
        return try RequestSignIn(key: key).header(of: url, method: method, body: body)
    }

    func signed(_ headers: [String: String], to url: URL, method: String, body: Data?) async throws -> [String: String] {
        guard !headers.keys.contains(where: { $0.caseInsensitiveCompare(Self.header) == .orderedSame }), let header = try await header(to: url, method: method, body: body) else { return headers }
        var signed = headers
        signed[Self.header] = header
        return signed
    }

    private func reaches(_ host: SignInHost) -> Bool {
        switch reach {
        case .hosts(let hosts): hosts.contains(host)
        case .anyHost: true
        }
    }
}
