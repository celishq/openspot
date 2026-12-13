import Foundation

struct StoreModeration: Sendable {
    private struct Proposal: PrintedRecord {
        let event, spot, title, version, author: String
        let created: Int

        var blocks: [[(String, String?)]] {
            [[("event", event), ("spot", spot), ("title", title), ("version", version), ("author", author)]]
        }

        init(_ release: StoreRelease) {
            event = release.id
            spot = release.last.spot
            title = release.title
            version = String(release.last.version)
            author = release.last.handle.map { "@\($0)" } ?? release.proof.owner.id
            created = release.event.createdAt
        }
    }

    let store: RelayStore
    let network: StoreNetwork
    let account: Account

    func proposed(_ form: PrintForm) async throws -> String {
        guard let signIn = try account.relaySignIn() else { throw Self.noAccount }
        let proposed = try await proposed(signedIn: signIn)
        guard form == .json || !proposed.isEmpty else { return "\(store.name) shows no proposed release to your key \(signIn.key.publicKey). Only an admin of the Store sees them.\n" }
        return try form.text(of: proposed.map(Proposal.init))
    }

    func proposed() async throws -> Set<String> {
        guard let signIn = try account.relaySignIn() else { return [] }
        return Set(try await proposed(signedIn: signIn).map(\.id))
    }

    private func proposed(signedIn signIn: RelaySignIn) async throws -> [StoreRelease] {
        let relay = network.relay(store.relay)
        let releases = try await relay.events(RelayFilter(kinds: [StoreRelease.kind]), signedIn: signIn).compactMap { try? StoreRelease(event: $0) }
        let labels = try await relay.events(RelayFilter(kinds: [StoreVerdict.kind]), signedIn: signIn)
        let judged = Set(labels.filter { StoreVerdict(label: $0) != nil }.compactMap { $0.value(of: "e") })
        return releases.filter { !judged.contains($0.id) }.sorted { ($0.event.createdAt, $0.id) > ($1.event.createdAt, $1.id) }
    }

    func published() async throws -> [String: PublishState] {
        Dictionary(uniqueKeysWithValues: try await mine().map { ($0.spot, $0.state) })
    }

    func mine(_ form: PrintForm) async throws -> String {
        try form.text(of: try await mine())
    }

    func mine() async throws -> [OwnRelease] {
        guard let signIn = try account.relaySignIn() else { return [] }
        let relay = network.relay(store.relay)
        let own = try await relay.events(RelayFilter(kinds: [StoreRelease.kind]), signedIn: signIn)
            .filter { $0.publicKey == signIn.key.publicKey }.compactMap { try? StoreRelease(event: $0) }
        let labels = try await relay.events(RelayFilter(kinds: [StoreVerdict.kind]), signedIn: signIn)
        var newest: [String: StoreRelease] = [:]
        for release in own where newest[release.last.spot].map({ ($0.last.version, $0.event.createdAt) < (release.last.version, release.event.createdAt) }) ?? true {
            newest[release.last.spot] = release
        }
        return newest.values.sorted { $0.last.spot < $1.last.spot }.map { release in
            let version = release.last.version
            let label = StoreVerdict.newest(of: release.id, in: labels)
            let state: PublishState = label.map { StoreVerdict(label: $0) == .approved ? .approved(version) : .rejected(version, reason: $0.content) } ?? .waiting(version)
            return OwnRelease(spot: release.last.spot, title: release.title, event: release.id, state: state)
        }
    }

    func fetch(_ event: String, into folder: URL) async throws -> URL {
        guard let signIn = try account.relaySignIn() else { throw Self.noAccount }
        let found = try await network.relay(store.relay).events(RelayFilter(ids: [event], kinds: [StoreRelease.kind]), signedIn: signIn)
        guard let release = found.lazy.compactMap({ try? StoreRelease(event: $0) }).first(where: { $0.id == event }) else { throw notShown(event) }
        let package = try await RelayStore.package(of: release.proof, named: SpotID(release.last.spot).folderName, title: release.title, from: network.blobs(store.blossom))
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appendingPathComponent("\(event).spot")
        try? FileManager.default.removeItem(at: file)
        try package.zip(to: file)
        return file
    }

    func judge(_ event: String, _ verdict: StoreVerdict, reason: String = "") async throws -> String {
        let act = verdict == .approved ? "approve a release of the Store" : "reject a release of the Store"
        guard let key = try await account.signing(to: act) else { throw Self.noAccount }
        let relay = network.relay(store.relay)
        let signIn = RelaySignIn(key: key)
        let found = try await relay.events(RelayFilter(ids: [event], kinds: [StoreRelease.kind]), signedIn: signIn)
        guard let release = found.lazy.compactMap({ try? StoreRelease(event: $0) }).first(where: { $0.id == event }) else { throw notShown(event) }
        let labels = try await relay.events(RelayFilter(kinds: [StoreVerdict.kind]), signedIn: signIn)
        let after = StoreVerdict.newest(of: release.id, in: labels).map { Date(timeIntervalSince1970: TimeInterval($0.createdAt + 1)) } ?? .distantPast
        do {
            try await relay.publish(verdict.sign(release, reason: reason, by: key, at: max(Date(), after)))
        } catch let fault as StoreFault {
            throw SpotError.failed(1, fault.errorDescription ?? "\(store.name) refused it.")
        }
        return "\(verdict == .approved ? "Approved" : "Rejected") \(release.title) Version \(release.last.version) in \(store.name).\n"
    }

    private func notShown(_ event: String) -> SpotError {
        SpotError.failed(1, "`\(event)` is not a release that \(store.name) shows you. Run `openspot store proposed` to see each one.")
    }

    private static let noAccount = SpotError.failed(1, "This Mac has no account. Share a spot once in the panel to make one.")
}
