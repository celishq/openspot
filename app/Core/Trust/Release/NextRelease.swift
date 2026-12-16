import Foundation

public struct NextRelease: Sendable {
    public typealias Signer = (owner: AccountRecord, key: AccountKey)

    public let id: String
    public let base: SpotProof?
    let package: SpotPackage
    let place: URL
    let places: AppPlaces
    private let isSignerChopNew: Bool

    @concurrent
    public init(_ spot: Spot, in folder: SpotsFolder, owner: String?, places: AppPlaces) async throws {
        let place = spot.url.deletingLastPathComponent()
        if let build = SpotBuild(folder: place) {
            let isFork = SpotProof(installedIn: place).map { $0.last.account != owner } ?? false
            if isFork || build.isDue() { try await build.run() }
        }
        _ = try await SpotTest(folder: place).run()
        if let fault = MachProgram.fault(of: spot.url, name: spot.name, manifest: Manifest(folder: place)) { throw SpotError.failed(1, fault) }
        let id = try Manifest.spotID(in: place)
        let package = try SpotPackage(sharing: spot, from: folder.scan())
        let proofs = places.proofs
        let own = owner.flatMap { proofs.read(account: $0, spot: id) } ?? SpotProof(installedIn: place)
        let kept = own.map { [$0] } ?? [] + proofs.read(spot: id)
        let written = SpotDigest(package.releaseFiles).written
        self.id = id
        let base = kept.first { SpotDigest(Array($0.last.files)).written == written } ?? own
        let ownRelease = base.flatMap { $0.last.account == owner ? $0.last : nil }
        self.base = base
        self.isSignerChopNew = ownRelease.map { release in
            ChopFiles.read(places.chop(of: release.account)).map { $0.hash != release.chop } ?? false
        } ?? false
        self.package = package
        self.place = place
        self.places = places
    }

    public var unchanged: SpotProof? {
        isSignerChopNew ? nil : base.flatMap { SpotDigest(Array($0.last.files)).written == SpotDigest(package.releaseFiles).written ? $0 : nil }
    }

    @concurrent
    public func signed(views: ViewLibrary = .standard(), by signer: @Sendable () async throws -> Signer?) async throws -> (package: SpotPackage, proof: SpotProof)? {
        let package = package.needsCompile ? try await package.compiled(views: views) : package
        if !isSignerChopNew, let base, (try? base.check(package.releaseFiles)) != nil { return (package.proving(base, blob: blob), base) }
        guard let (owner, key) = try await signer() else { return nil }
        let chain = try owner.chain(known: places.knownChains)
        let chop = ChopFiles.read(places.chop(of: chain.id))
        let proof = try package.signed(spot: id, over: base, by: chain, key: key, handle: owner.handle, chop: chop?.hash)
        try places.proofs.keep(proof)
        try places.proofs.keepBlobs(package.files.filter { !SpotDigest.isBuilt($0.path) }.map(\.contents) + (chop?.blobs ?? []))
        return (package.proving(proof, blob: blob), proof)
    }

    private func blob(_ hash: String) -> Data? {
        places.proofs.readBlob(hash) ?? FileHash.readBlob(hash, in: place.appendingPathComponent(SpotProof.folder).appendingPathComponent(SpotProof.blobsName))
    }
}
