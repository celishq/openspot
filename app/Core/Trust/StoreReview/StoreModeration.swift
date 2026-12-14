import Foundation

struct StoreModeration: Sendable {
    private struct Proposal: PrintedRecord {
        let event, spot, title, version, author: String
        let created: Int
        let tests: Bool

        var blocks: [[(String, String?)]] {
            [[("event", event), ("spot", spot), ("title", title), ("version", version), ("author", author), ("tests", tests ? "yes" : "no")]]
        }

        init(_ release: StoreRelease) {
            event = release.id
            spot = release.last.spot
            title = release.title
            version = String(release.last.version)
            author = release.last.handle.map { "@\($0)" } ?? release.proof.owner.id
            created = release.event.createdAt
            tests = release.manifest.test != nil
        }
    }

    let store: RelayStore
    let network: StoreNetwork
    let account: Account

    func proposed(_ form: PrintForm) async throws -> String {
        guard let signIn = try account.signInKey().map(RelaySignIn.init) else { throw Self.noAccount }
        let proposed = try await proposed(signedIn: signIn)
        guard form == .json || !proposed.isEmpty else { return "\(store.name) shows no proposed release to your key \(signIn.key.publicKey). Only an admin of the Store sees them.\n" }
        return try form.text(of: proposed.map(Proposal.init))
    }

    func proposed() async throws -> Set<String> {
        guard let signIn = try account.signInKey().map(RelaySignIn.init) else { return [] }
        return Set(try await proposed(signedIn: signIn).map(\.id))
    }

    private func proposed(signedIn signIn: RelaySignIn) async throws -> [StoreRelease] {
        let relay = network.relay(store.relay)
        let releases = try await relay.events(RelayFilter(kinds: [StoreRelease.kind]), signedIn: signIn).compactMap { try? StoreRelease(event: $0) }
        let judged = StoreLabels(try await relay.events(RelayFilter(kinds: [StoreLabel.kind]), signedIn: signIn)).judged
        return releases.filter { !judged.contains($0.id) }.sorted { ($0.event.createdAt, $0.id) > ($1.event.createdAt, $1.id) }
    }

    func fetch(_ event: String, into folder: URL) async throws -> URL {
        guard let signIn = try account.signInKey().map(RelaySignIn.init) else { throw Self.noAccount }
        let found = try await network.relay(store.relay).events(RelayFilter(ids: [event], kinds: [StoreRelease.kind]), signedIn: signIn)
        guard let release = found.lazy.compactMap({ try? StoreRelease(event: $0) }).first(where: { $0.id == event }) else { throw notShown(event) }
        let package = try await RelayCopy.package(of: release.proof, named: SpotID(release.last.spot).folderName, title: release.title, from: network.blobs(store.blossom))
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
        let labels = StoreLabels(try await relay.events(RelayFilter(kinds: [StoreLabel.kind]), signedIn: signIn))
        let after = labels.newestVerdict(of: release.id).map { Date(timeIntervalSince1970: TimeInterval($0.event.createdAt + 1)) } ?? .distantPast
        do {
            try await relay.publish(StoreLabel.sign(verdict, on: release, reason: reason, by: key, at: max(Date(), after)))
        } catch let fault as StoreFault {
            throw SpotError.failed(1, fault.errorDescription ?? "\(store.name) refused it.")
        }
        return "\(verdict == .approved ? "Approved" : "Rejected") \(release.title) Version \(release.last.version) in \(store.name).\n"
    }

    func remove(_ spot: String, reason: String) async throws -> String {
        guard let signIn = try account.signInKey().map(RelaySignIn.init) else { throw Self.noAccount }
        let relay = network.relay(store.relay)
        let found = try await relay.events(RelayFilter(kinds: [StoreRelease.kind], tags: ["i": [spot]]), signedIn: signIn).compactMap { try? StoreRelease(event: $0) }
        let listings = SpotListing.newest(found.filter { $0.last.spot == spot })
        let isOwn = { (release: StoreRelease) in release.proof.owner.current == signIn.key.publicKey }
        guard let release = listings.values.first(where: isOwn) ?? (listings.count == 1 ? listings.values.first : nil) else {
            if listings.isEmpty { throw SpotError.failed(1, "\(store.name) shows you no spot `\(spot)`. Run `openspot store releases` to see yours.") }
            throw SpotError.failed(1, "\(listings.count) accounts publish `\(spot)`, so Openspot can't tell which one to remove.")
        }
        guard isOwn(release) || !reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw SpotError.failed(1, "\(release.title) isn't your spot, so give the reason its author reads: `openspot store remove \(spot) <reason>`.")
        }
        guard let key = try await account.signing(to: "remove a spot from the Store") else { throw Self.noAccount }
        do {
            try await relay.publish(StoreLabel.removal(of: release, reason: reason, by: key, at: Date()))
        } catch let fault as StoreFault {
            throw SpotError.failed(1, fault.errorDescription ?? "\(store.name) refused it.")
        }
        return "Removed \(release.title) from \(store.name).\n"
    }

    private func notShown(_ event: String) -> SpotError {
        SpotError.failed(1, "`\(event)` is not a release that \(store.name) shows you. Run `openspot store proposed` to see each one.")
    }

    private static let noAccount = SpotError.failed(1, "This Mac has no account. Share a spot once in the panel to make one.")
}
