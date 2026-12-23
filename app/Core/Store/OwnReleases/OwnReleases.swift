import Foundation

struct OwnReleases: Sendable {
    let store: RelayStore
    let network: StoreNetwork
    let account: Account

    func text(_ form: PrintForm) async throws -> String {
        try form.text(of: try await read())
    }

    func read() async throws -> [OwnRelease] {
        guard let signIn = try account.signInKey().map(RelaySignIn.init) else { return [] }
        return try await StoreLedger.read(from: network.relay(store.relay), signedIn: signIn).own(of: account.status().id, signedBy: signIn.key.publicKey)
    }
}
