import Foundation

struct SignInPolicy: Sendable {
    static let header = "Authorization"
    static let none = SignInPolicy(hosts: [], key: { nil })

    let hosts: Set<SignInHost>
    let key: @Sendable () throws -> AccountKey?

    func signed(_ headers: [String: String], to url: URL, method: String, body: Data?) throws -> [String: String] {
        guard let host = SignInHost(url: url), hosts.contains(host), !headers.keys.contains(where: { $0.caseInsensitiveCompare(Self.header) == .orderedSame }) else { return headers }
        guard let key = try key() else { throw SpotError.fault("Openspot has no account to sign in to \(host.text) with. Make one in Settings.") }
        var signed = headers
        signed[Self.header] = try RequestSignIn(key: key).header(of: url, method: method, body: body)
        return signed
    }
}
