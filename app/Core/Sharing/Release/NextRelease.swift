import Foundation

public struct NextRelease: Sendable {
    public typealias Signer = (owner: AccountRecord, key: AccountKey)

    public let id: String
    public let base: SpotProof?
    let package: SpotPackage
    let lineage: SpotLineage
    let places: AppPlaces
    private let isSignerChopNew: Bool

    @concurrent
    public init(_ spot: Spot, in folder: SpotsFolder, owner: String?, places: AppPlaces) async throws {
        let place = spot.url.deletingLastPathComponent()
        if let build = SpotBuild(folder: place) {
            let isFork = SpotProof(installedIn: place).map { !$0.accepts(owner) } ?? false
            if isFork || build.isDue() { try await build.run() }
        }
        _ = try await SpotTest(folder: place).run()
        if let fault = SpotProgram(contentsOf: spot.url, name: spot.name, manifest: Manifest(folder: place))?.fault { throw SpotError.failed(1, fault) }
        let named = try Manifest.spotID(in: place)
        let lineage = SpotLineage(of: place, in: places.proofs)
        self.lineage = lineage
        id = lineage.spot ?? named
        let package = try SpotPackage(sharing: spot, from: folder.scan()).naming(id: id)
        let base = lineage.readBase(of: owner, for: package)
        let ownRelease = base.flatMap { $0.accepts(owner) ? $0.last : nil }
        self.base = base
        self.package = try ownRelease.map { try package.holdingProgram(of: $0, blob: lineage.readBlob) } ?? package
        isSignerChopNew = ownRelease.map { release in
            let chop = places.chop(of: release.account)
            return release.account == owner && chop.isFound() && ChopFiles.read(chop)?.hash != release.chop
        } ?? false
        self.places = places
    }

    public var unchanged: SpotProof? {
        isSignerChopNew ? nil : base.flatMap { $0.signs(SpotDigest(package.releaseFiles)) ? $0 : nil }
    }

    @concurrent
    public func signed(views: ViewLibrary = .standard(), by signer: @Sendable () async throws -> Signer?) async throws -> (package: SpotPackage, proof: SpotProof)? {
        let package = package.needsCompile ? try await package.compiled(views: views) : package
        if !isSignerChopNew, let base, (try? base.check(package.releaseFiles)) != nil { return (package.proving(base, blob: lineage.readBlob), base) }
        guard let (owner, key) = try await signer() else { return nil }
        let chain = try owner.chain(known: places.knownChains)
        let chop = ChopFiles.read(places.chop(of: chain.id))
        let proof = try package.signed(spot: id, over: base, by: chain, key: key, handle: owner.handle, chop: chop?.hash)
        try lineage.keep(proof)
        try places.proofs.keepBlobs(package.files.filter { !SpotDigest.isBuilt($0.path) }.map(\.contents) + (chop?.blobs ?? []))
        return (package.proving(proof, blob: lineage.readBlob), proof)
    }
}
