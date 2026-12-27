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
    let known: KnownReleases

    init(in places: AppPlaces, by account: Account) throws {
        guard let network = places.network else { throw ServerFault.noNetwork }
        store = places.defaultStore(in: places.config.read())
        self.network = network
        self.account = account
        known = places.knownReleases
    }

    func proposed(_ form: PrintForm) async throws -> String {
        let signIn = try signIn()
        let proposed = try await StoreLedger.read(from: network.relay(store.relay), signedIn: signIn).proposed
        known.add(proposed)
        guard form == .json || !proposed.isEmpty else { return "\(store.name) shows no proposed release to your key \(signIn.key.publicKey). Only an admin of the Store sees them.\n" }
        return try form.text(of: proposed.map(Proposal.init))
    }

    @concurrent
    func fetch(_ event: String, into folder: URL) async throws -> StoreSource {
        let signIn = try signIn()
        let release = try await release(event, signedIn: signIn)
        let package = try await RelayStore.package(of: release.proof, named: SpotID(release.last.spot).folderName, title: release.title, from: network.blobs(store.blossom))
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appendingPathComponent("\(event).spot")
        try? FileManager.default.removeItem(at: file)
        try package.zip(to: file)
        return try StoreSource(file: file)
    }

    func judge(_ event: String, _ verdict: StoreVerdict, reason: String = "") async throws -> String {
        guard let key = try await account.signing(to: verdict.reasonToSign) else { throw Self.noAccount }
        let relay = network.relay(store.relay)
        let signIn = RelaySignIn(key: key)
        let release = try await release(event, signedIn: signIn)
        try await sending {
            try await relay.publish(signedIn: signIn, after: RelayFilter(kinds: [StoreLabel.kind])) { labels in
                let after = StoreLabels(labels).newestVerdict(of: release.id).map { Date(timeIntervalSince1970: TimeInterval($0.event.createdAt + 1)) } ?? .distantPast
                return try StoreLabel.sign(verdict, on: release, reason: reason, by: key, at: max(Date(), after))
            }
        }
        return "\(verdict.title) \(release.titleAndVersion) in \(store.name).\n"
    }

    func remove(_ spot: String, of owner: String? = nil, reason: String) async throws -> String {
        let signIn = try signIn()
        let relay = network.relay(store.relay)
        let found = try await relay.events(RelayFilter(kinds: [StoreRelease.kind], tags: ["i": [spot]]), signedIn: signIn).compactMap { try? StoreRelease(event: $0) }
        let listings = SpotListing.newest(found.filter { $0.last.spot == spot && (owner == nil || $0.proof.owner.id == owner) })
        let isOwn = { (release: StoreRelease) in release.proof.owner.current == signIn.key.publicKey }
        guard let release = listings.values.first(where: isOwn) ?? (listings.count == 1 ? listings.values.first : nil) else {
            if listings.isEmpty { throw SpotError.failed(1, "\(store.name) shows you no spot `\(spot)`. Run `openspot store releases` to see yours.") }
            throw SpotError.failed(1, "\(listings.count) accounts publish `\(spot)`, so Openspot can't tell which one to remove.")
        }
        guard isOwn(release) || !reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw SpotError.failed(1, "\(release.title) isn't your spot, so give the reason its author reads: `openspot store remove \(spot) <reason>`.")
        }
        guard let key = try await account.signing(to: "remove a spot from the Store") else { throw Self.noAccount }
        try await sending { try await relay.publish(StoreLabel.removal(of: release, reason: reason, by: key, at: Date())) }
        return "Removed \(release.title) from \(store.name).\n"
    }

    private func signIn() throws -> RelaySignIn {
        guard let key = try account.signInKey() else { throw Self.noAccount }
        return RelaySignIn(key: key)
    }

    private func sending(_ send: () async throws -> Void) async throws {
        do {
            try await send()
        } catch let fault as ServerFault {
            throw SpotError.failed(1, fault.errorDescription ?? "\(store.name) refused it.")
        }
    }

    private func release(_ event: String, signedIn signIn: RelaySignIn) async throws -> StoreRelease {
        if let release = known[event] { return release }
        let found = try await network.relay(store.relay).events(RelayFilter(ids: [event], kinds: [StoreRelease.kind]), signedIn: signIn)
        guard let release = found.lazy.compactMap({ try? StoreRelease(event: $0) }).first(where: { $0.id == event }) else {
            throw SpotError.failed(1, "`\(event)` is not a release that \(store.name) shows you. Run `openspot store proposed` to see each one.")
        }
        known.add([release])
        return release
    }

    private static let noAccount = SpotError.failed(1, "This Mac has no account. Share a spot once in the panel to make one.")
}
