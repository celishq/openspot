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
        return "Published \(spot.name) Version \(proof.version), signed by \(proof.author.name), to \(folder.appendingPathComponent(root).path).\n"
    }

    static func allows(proof: SpotProof?, isCore: Bool, isEdited: Bool, account: String?) -> Bool {
        !isCore && (isEdited || proof?.releases.first.map { $0.account == account } ?? true)
    }

    static func isCore(_ spot: Spot, in folder: SpotsFolder) -> Bool {
        folder.isCore(spot) || folder.ships(id: SpotsFolder.coreID(of: spot))
    }

    func publish(_ id: String, at place: URL? = nil, to store: RelayStore) async throws -> String {
        let (spot, _) = try find(id, at: place)
        guard !Self.isCore(spot, in: places.spots) else { throw SpotError.failed(1, "\(spot.name) comes with Openspot, so it isn't yours to publish.") }
        let proof = places.readProof(of: spot)
        let isEdited = proof.map { SpotDigest(Array($0.last.files)).written != SpotPackage.written(at: spot.url.deletingLastPathComponent()) } ?? false
        guard Self.allows(proof: proof, isCore: false, isEdited: isEdited, account: try places.account.record()?.account) else {
            throw SpotError.failed(1, "\(spot.name) isn't yours to publish. Change it first, and it publishes as your own.")
        }
        return try await publish(signed(id, at: place).package, to: store)
    }

    func publish(_ package: SpotPackage, to store: RelayStore) async throws -> String {
        guard let proof = package.proof, let root = package.roots.first, let manifest = package.text(of: Manifest.fileName, in: root) else {
            throw SpotError.failed(1, "This spot has no proof or no spot.toml, so the Store can't list it.")
        }
        let name = Manifest(text: manifest, folder: root).title ?? proof.last.spot
        guard let key = try await account.signing(), key.publicKey == proof.last.event.publicKey else {
            throw SpotError.failed(1, "This Mac's account key didn't sign \(name) Version \(proof.version), so it can't publish it. Change the spot, then publish again.")
        }
        guard let network = places.network else { throw StoreFault.noNetwork }
        let blobs = package.files.map(\.contents) + package.blobs.values + [Data(proof.text.utf8)]
        let server = network.blobs(store.blossom)
        var seen = Set<String>()
        var missing: [Data] = []
        for data in blobs where seen.insert(FileHash.hex(of: data)).inserted {
            if try await !server.has(FileHash.hex(of: data)) { missing.append(data) }
        }
        try await server.upload(missing, by: key)
        let release = try StoreRelease.sign(proof: proof, manifest: manifest, blossom: store.blossom, by: key)
        try await network.relay(store.relay).publish(release.event)
        return "Published \(name) Version \(proof.version) to \(store.name). Its event is \(release.id).\n"
    }

    private func find(_ id: String, at place: URL?) throws -> (spot: Spot, folder: SpotsFolder) {
        let folder = place.map { SpotsFolder(url: $0.deletingLastPathComponent()) } ?? places.spots
        let scan = try folder.scan()
        let found = place.map { place in scan.spots.first { $0.url.deletingLastPathComponent().standardizedFileURL == place.standardizedFileURL } }
            ?? scan.spots.first { $0.id == id }
        guard let spot = found else {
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
