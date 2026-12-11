import Foundation

struct Publication: Sendable {
    let places: AppPlaces
    let account: Account
    var views = ViewLibrary.standard()

    func publish(_ id: String, at place: URL? = nil, to store: URL) async throws -> String {
        let (spot, package, proof) = try await sign(id, at: place)
        try package.write(to: store)
        let root = package.roots.first ?? ""
        return "Published \(spot.name) Version \(proof.version), signed by \(proof.author.name), to \(store.appendingPathComponent(root).path).\n"
    }

    func publish(_ id: String, at place: URL? = nil, to store: RelayStore) async throws -> String {
        let (spot, package, proof) = try await sign(id, at: place)
        guard let key = try await account.signing(), key.publicKey == proof.last.event.publicKey else {
            throw SpotError.failed(1, "This Mac's account key didn't sign \(spot.name) Version \(proof.version), so it can't publish it. Change the spot, then publish again.")
        }
        guard let root = package.roots.first, let manifest = package.text(of: Manifest.fileName, in: root) else {
            throw SpotError.failed(1, "\(spot.name) has no spot.toml, so the Store can't list it.")
        }
        let blobs = package.files.map(\.contents) + package.blobs.values + [Data(proof.text.utf8)]
        let server = places.network.blobs(store.blossom)
        var seen = Set<String>()
        var missing: [Data] = []
        for data in blobs where seen.insert(FileHash.hex(of: data)).inserted {
            if try await !server.has(FileHash.hex(of: data)) { missing.append(data) }
        }
        try await server.upload(missing, by: key)
        let release = try StoreRelease.sign(proof: proof, manifest: manifest, blossom: store.blossom, by: key)
        try await places.network.relay(store.relay).publish(release.event)
        return "Published \(spot.name) Version \(proof.version) to \(store.name). Its event is \(release.id).\n"
    }

    private func sign(_ id: String, at place: URL?) async throws -> (spot: Spot, package: SpotPackage, proof: SpotProof) {
        let folder = place.map { SpotsFolder(url: $0.deletingLastPathComponent()) } ?? places.spots
        let scan = try folder.scan()
        let found = place.map { place in scan.spots.first { $0.url.deletingLastPathComponent().standardizedFileURL == place.standardizedFileURL } }
            ?? scan.spots.first { $0.id == id }
        guard let spot = found else {
            throw SpotError.failed(1, "Openspot has no spot \(id). Run `openspot spot list` to see each one.")
        }
        guard let owner = try places.account.record() else {
            throw SpotError.failed(1, "This Mac has no account to sign \(spot.name). Share a spot once in the panel to make one.")
        }
        let release = try await NextRelease(spot, in: folder, owner: owner.account, places: places)
        let signing = account
        let signed = try await release.signed(views: views) { try await signing.signing().map { (owner, $0) } }
        guard let package = signed, let proof = package.proof else { throw SpotError.failed(1, "This Mac has no account to sign \(spot.name).") }
        return (spot, package, proof)
    }
}
