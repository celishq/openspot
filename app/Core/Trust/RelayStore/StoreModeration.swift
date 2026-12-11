import Foundation

struct StoreModeration: Sendable {
    private struct Proposal: PrintedRecord {
        let event, spot, title, version, author: String

        var blocks: [[(String, String?)]] {
            [[("event", event), ("spot", spot), ("title", title), ("version", version), ("author", author)]]
        }

        init(_ release: StoreRelease) {
            event = release.id
            spot = release.last.spot
            title = release.title
            version = String(release.last.version)
            author = release.last.handle.map { "@\($0)" } ?? release.proof.owner.id
        }
    }

    let store: RelayStore
    let network: StoreNetwork
    let account: Account

    func proposed() async throws -> String {
        let key = try await signingKey(to: "see the proposed releases of the Store")
        let relay = network.relay(store.relay)
        let signIn = RelaySignIn(key: key)
        let releases = try await relay.events(RelayFilter(kinds: [StoreRelease.kind]), signedIn: signIn).compactMap { try? StoreRelease(event: $0) }
        let labels = try await relay.events(RelayFilter(kinds: [StoreApproval.kind]), signedIn: signIn)
        let approved = Set(labels.filter(StoreApproval.approves).compactMap { $0.value(of: "e") })
        let proposed = releases.filter { !approved.contains($0.id) }.sorted { ($0.event.createdAt, $0.id) > ($1.event.createdAt, $1.id) }
        guard !proposed.isEmpty else { return "\(store.name) shows no proposed release to your key \(key.publicKey). Only an admin of the Store sees them.\n" }
        return try PrintForm.frame.text(of: proposed.map(Proposal.init))
    }

    func approve(_ event: String) async throws -> String {
        let key = try await signingKey(to: "approve a release of the Store")
        let relay = network.relay(store.relay)
        let found = try await relay.events(RelayFilter(ids: [event], kinds: [StoreRelease.kind]), signedIn: RelaySignIn(key: key))
        guard let release = found.lazy.compactMap({ try? StoreRelease(event: $0) }).first(where: { $0.id == event }) else {
            throw SpotError.failed(1, "`\(event)` is not a release that \(store.name) shows you. Run `openspot store proposed` to see each one.")
        }
        do {
            try await relay.publish(StoreApproval.sign(release, by: key))
        } catch let fault as RelayFault {
            throw SpotError.failed(1, fault.errorDescription ?? "\(store.name) refused the approval.")
        }
        return "Approved \(release.title) Version \(release.last.version) in \(store.name).\n"
    }

    private func signingKey(to act: String) async throws -> AccountKey {
        guard let key = try await account.signing(to: act) else { throw SpotError.failed(1, "This Mac has no account. Share a spot once in the panel to make one.") }
        return key
    }
}
