import Foundation

struct StoreLedger: Sendable {
    let releases: [StoreRelease]
    let labels: StoreLabels

    static func read(from relay: Relay, signedIn signIn: RelaySignIn) async throws -> StoreLedger {
        let events = try await relay.events(RelayFilter(kinds: [StoreRelease.kind, StoreLabel.kind]), signedIn: signIn)
        return StoreLedger(releases: events.compactMap { try? StoreRelease(event: $0) }, labels: StoreLabels(events))
    }

    var proposed: [StoreRelease] {
        let judged = labels.judged
        return releases.filter { !judged.contains($0.id) }.sorted { ($0.event.createdAt, $0.id) > ($1.event.createdAt, $1.id) }
    }

    func removals(by key: String) -> StoreRemovals {
        let own = SpotListing.newest(releases).values.filter { $0.proof.owner.current == key && labels.removal(of: $0) == nil }
        return StoreRemovals(own: Set(own.map { SpotListing($0) }), isAdmin: labels.hasVerdict(by: key))
    }

    func own(of account: String?, signedBy key: String) -> [OwnRelease] {
        let own = releases.filter { $0.event.publicKey == key || $0.proof.accepts(account) }
        return SpotListing.newest(own).values.sorted { $0.last.spot < $1.last.spot }.map { release in
            OwnRelease(spot: release.last.spot, account: release.proof.owner.id, title: release.title, event: release.id, version: release.last.version, status: labels.status(of: release))
        }
    }
}
