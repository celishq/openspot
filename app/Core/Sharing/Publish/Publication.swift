import Foundation

final class Publication: Equatable, Sendable {
    let places: AppPlaces
    let account: Account
    let views: ViewLibrary

    init(places: AppPlaces, account: Account, views: ViewLibrary = .standard()) {
        self.places = places
        self.account = account
        self.views = views
    }

    static func == (one: Publication, other: Publication) -> Bool {
        one === other
    }

    func sign(_ id: String, at place: URL? = nil, into folder: URL) async throws -> String {
        let (spot, package, proof) = try await signed(id, at: place)
        try package.write(to: folder)
        let root = package.roots.first ?? ""
        return "Published \(spot.name) Version \(proof.version), signed by \(proof.signer.name), to \(folder.appendingPathComponent(root).path).\n"
    }

    func publish(_ id: String, at place: URL? = nil, to store: RelayStore) async throws -> String {
        let (spot, _) = try find(id, at: place)
        switch SpotOwnership.read(spot, proof: places.readProof(of: spot), account: try places.account.record()?.account, in: places.spots) {
        case .yours: break
        case .shipped: throw SpotError.failed(1, "\(spot.name) comes with Openspot, so it isn't yours to publish.")
        case .others: throw SpotError.failed(1, "\(spot.name) isn't yours to publish. Change it first, and it publishes as your own.")
        }
        return try await publish(signed(id, at: place).package, to: store)
    }

    func publish(_ package: SpotPackage, to store: RelayStore) async throws -> String {
        defer { places.published.beat() }
        guard let proof = package.proof, let root = package.roots.first, let manifest = package.text(of: Manifest.fileName, in: root) else {
            throw SpotError.failed(1, "This spot has no proof or no spot.toml, so the Store can't list it.")
        }
        let name = Manifest(text: manifest, folder: root).title ?? proof.last.spot
        let isSigner = { (key: AccountKey) in key.publicKey == proof.last.event.publicKey }
        guard let key = try await account.signing(), try isSigner(key) || proof.accepts(places.account.record()?.account) else {
            throw SpotError.failed(1, "This Mac's account key didn't sign \(name) Version \(proof.version), so it can't publish it. Change the spot, then publish again.")
        }
        guard let network = places.network else { throw ServerFault.noNetwork }
        let relay = network.relay(store.relay)
        let proofHash = FileHash.hex(of: Data(proof.text.utf8))
        let held = try await relay.events(RelayFilter(kinds: [StoreRelease.kind], tags: ["x": [proofHash]]), signedIn: RelaySignIn(key: key))
        if let release = held.first(where: { $0.publicKey == proof.last.event.publicKey }) {
            return "\(name) Version \(proof.version) is already in \(store.name). Its event is \(release.id).\n"
        }
        guard isSigner(key) else {
            throw SpotError.failed(1, "\(proof.signer.name) signed \(name) Version \(proof.version), and \(store.name) doesn't show it, so only they can publish it. Change the spot to publish the next version.")
        }
        let blobs = package.files.map(\.contents) + package.blobs.values + [Data(proof.text.utf8)]
        let server = network.blobs(store.blossom)
        var seen = Set<String>()
        var missing: [Data] = []
        for data in blobs where seen.insert(FileHash.hex(of: data)).inserted {
            if try await !server.has(FileHash.hex(of: data)) { missing.append(data) }
        }
        try await server.upload(missing, by: key)
        let release = try StoreRelease.sign(proof: proof, manifest: manifest, blossom: store.blossom, by: key)
        try await relay.publish(release.event)
        return "Published \(name) Version \(proof.version) to \(store.name). Its event is \(release.id).\n"
    }

    private func find(_ id: String, at place: URL?) throws -> (spot: Spot, folder: SpotsFolder) {
        let folder = place.map { SpotsFolder(url: $0.deletingLastPathComponent()) } ?? places.spots
        let scan = try folder.scan()
        let found = place.map { place in scan.spots.first { $0.url.deletingLastPathComponent().standardizedFileURL == place.standardizedFileURL } }
            ?? scan.spots.first { $0.id == id }
        guard let spot = found else {
            let named = place.map { Manifest(folder: $0).id ?? $0.deletingPathExtension().lastPathComponent } ?? id
            if let refusal = scan.refused.first(where: { $0.file == named }) {
                throw SpotError.failed(1, "Openspot can't publish \(named): \(refusal.reason)")
            }
            throw SpotError.failed(1, "Openspot has no spot \(id). Run `openspot spot list` to see each one.")
        }
        return (spot, folder)
    }

    private func signed(_ id: String, at place: URL?) async throws -> (spot: Spot, package: SpotPackage, proof: SpotProof) {
        let (spot, folder) = try find(id, at: place)
        guard let owner = try places.account.record() else {
            throw SpotError.failed(1, "This Mac has no account to sign \(spot.name). Share a spot once in the panel to make one.")
        }
        let release = try await NextRelease(spot, in: folder, owner: owner.account, places: places)
        let signing = account
        guard case let (package, proof)? = try await release.signed(views: views, by: { try await signing.signing().map { (owner, $0) } }) else {
            throw SpotError.failed(1, "This Mac has no account to sign \(spot.name).")
        }
        return (spot, package, proof)
    }
}
