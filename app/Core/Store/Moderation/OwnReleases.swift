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
        let relay = network.relay(store.relay)
        let mine = try account.status().id
        let own = try await relay.events(RelayFilter(kinds: [StoreRelease.kind]), signedIn: signIn)
            .compactMap { try? StoreRelease(event: $0) }.filter { $0.event.publicKey == signIn.key.publicKey || $0.proof.accepts(mine) }
        let labels = StoreLabels(try await relay.events(RelayFilter(kinds: [StoreLabel.kind]), signedIn: signIn))
        return SpotListing.newest(own).values.sorted { $0.last.spot < $1.last.spot }.map { release in
            OwnRelease(spot: release.last.spot, title: release.title, event: release.id, version: release.last.version, status: labels.status(of: release))
        }
    }
}
