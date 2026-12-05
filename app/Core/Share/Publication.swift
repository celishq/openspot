import Foundation

struct Publication: Sendable {
    let places: AppPlaces
    let account: Account
    var views = ViewLibrary.standard()

    static func read(_ spot: Spot, in folder: SpotsFolder, owner: String?, proofs: Proofs) async throws -> (id: String, package: SpotPackage, base: SpotProof?) {
        let place = spot.url.deletingLastPathComponent()
        if let build = SpotBuild(folder: place) {
            let isFork = SpotProof(installedIn: place).map { $0.last.account != owner } ?? false
            if isFork || build.isDue() { try await build.run() }
        }
        if let fault = MachProgram.fault(of: spot.url, name: spot.name, manifest: Manifest(folder: place)) { throw SpotError.failed(1, fault) }
        let id = try Manifest.spotID(in: place)
        let package = try SpotPackage(sharing: spot, from: folder.scan())
        let own = owner.flatMap { proofs.read(account: $0, spot: id) } ?? SpotProof(installedIn: place)
        let kept = own.map { [$0] } ?? [] + proofs.read(spot: id)
        let written = SpotDigest(package.releaseFiles).written
        return (id, package, kept.first { SpotDigest(Array($0.last.files)).written == written } ?? own)
    }

    func publish(_ id: String, at place: URL? = nil, to store: URL) async throws -> String {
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
        let proofs = places.proofs
        let read = try await Self.read(spot, in: folder, owner: owner.account, proofs: proofs)
        let package = read.package.needsCompile ? try await read.package.compiled(views: views) : read.package
        let proof: SpotProof
        if let base = read.base, (try? base.check(package.releaseFiles)) != nil {
            proof = base
        } else {
            guard let key = try await account.signing() else { throw SpotError.failed(1, "This Mac has no account to sign \(spot.name).") }
            let chain = try owner.chain(known: places.knownChains)
            let chop = ChopFiles.read(places.chop(of: chain.id))
            proof = try package.signed(spot: read.id, over: read.base, by: chain, key: key, handle: owner.handle, chop: chop?.hash)
            try proofs.keep(proof)
            try proofs.keepBlobs(package.files.filter { !SpotDigest.isBuilt($0.path) }.map(\.contents) + (chop?.blobs ?? []))
        }
        let beside = spot.url.deletingLastPathComponent().appendingPathComponent(SpotProof.folder).appendingPathComponent(SpotProof.blobsName)
        try package.proving(proof) { proofs.readBlob($0) ?? (try? Data(contentsOf: beside.appendingPathComponent($0))) }.write(to: store)
        let root = package.roots.first ?? ""
        return "Published \(spot.name) Version \(proof.version), signed by \(proof.author.name), to \(store.appendingPathComponent(root).path).\n"
    }
}
