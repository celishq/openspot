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
        let own = try await relay.events(RelayFilter(kinds: [StoreRelease.kind]), signedIn: signIn)
            .filter { $0.publicKey == signIn.key.publicKey }.compactMap { try? StoreRelease(event: $0) }
        let labels = try await relay.events(RelayFilter(kinds: [StoreVerdict.kind]), signedIn: signIn)
        var newest: [String: StoreRelease] = [:]
        for release in own where newest[release.last.spot].map({ ($0.last.version, $0.event.createdAt) < (release.last.version, release.event.createdAt) }) ?? true {
            newest[release.last.spot] = release
        }
        return newest.values.sorted { $0.last.spot < $1.last.spot }.map { release in
            let label = StoreVerdict.newest(of: release.id, in: labels)
            let verdict: ReleaseStatus = label.map { StoreVerdict(label: $0) == .approved ? .approved : .rejected(reason: $0.content) } ?? .waiting
            let status = StoreRemoval.taking(release, in: labels).map { .removed(reason: $0.reason) } ?? verdict
            return OwnRelease(spot: release.last.spot, title: release.title, event: release.id, version: release.last.version, status: status)
        }
    }
}
