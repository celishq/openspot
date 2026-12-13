import Foundation

struct SignInPolicy: Sendable {
    static let header = "Authorization"
    static let none = SignInPolicy(hosts: [], key: { nil })

    let hosts: Set<SignInHost>?
    let key: @Sendable () async throws -> AccountKey?

    static func anyHost(key: @escaping @Sendable () async throws -> AccountKey?) -> SignInPolicy {
        SignInPolicy(hosts: nil, key: key)
    }

    func header(to url: URL, method: String, body: Data?) async throws -> String? {
        guard let host = SignInHost(url: url), hosts?.contains(host) ?? true else { return nil }
        guard let key = try await key() else { throw SpotError.fault("Openspot has no account to sign in to \(host.text) with. Make one in Settings.") }
        return try RequestSignIn(key: key).header(of: url, method: method, body: body)
    }

    func signed(_ headers: [String: String], to url: URL, method: String, body: Data?) async throws -> [String: String] {
        guard !headers.keys.contains(where: { $0.caseInsensitiveCompare(Self.header) == .orderedSame }), let header = try await header(to: url, method: method, body: body) else { return headers }
        var signed = headers
        signed[Self.header] = header
        return signed
    }
}
