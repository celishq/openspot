import Foundation

struct SpotLineage {
    let folder: URL
    let spot: String?
    let installed: SpotProof?
    private let proofs: Proofs

    init(of folder: URL, in proofs: Proofs) {
        self.folder = folder
        self.proofs = proofs
        installed = SpotProof(installedIn: folder)
        spot = installed?.last.spot ?? Manifest(folder: folder).id
    }

    func readSigned() -> SpotProof? {
        guard let spot, let written = SpotPackage.written(at: folder) else { return installed }
        return ([installed].compactMap(\.self) + proofs.read(spot: spot)).filter { $0.signs(written) }
            .max { $0.last.event.createdAt < $1.last.event.createdAt } ?? installed
    }

    func readListing(of account: String, named id: String, signed: SpotProof?) -> SpotListing {
        [signed, readFollowed(by: account)].compactMap(\.self).first { $0.accepts(account) }.map { SpotListing($0) } ?? SpotListing(spot: spot ?? id, account: account)
    }

    func readBase(of owner: String?, for package: SpotPackage) -> SpotProof? {
        let followed = readFollowed(by: owner)
        let files = SpotDigest(package.releaseFiles)
        return (followed.map { [$0] } ?? spot.map(proofs.read(spot:)) ?? []).first { $0.signs(files) } ?? followed
    }

    func keep(_ proof: SpotProof) throws {
        if let own = readOwn(of: proof.last.account), let installed, !own.holds(installed.last.id), !installed.follows(own) {
            try proof.write(beside: folder)
        } else {
            try proofs.keep(proof)
        }
    }

    func readBlob(_ hash: String) -> Data? {
        proofs.readBlob(hash) ?? FileHash.readBlob(hash, in: folder.appendingPathComponent(SpotProof.folder).appendingPathComponent(SpotProof.blobsName))
    }

    private func readOwn(of owner: String?) -> SpotProof? {
        guard let owner, let spot else { return nil }
        return proofs.read(account: owner, spot: spot)
    }

    private func readFollowed(by owner: String?) -> SpotProof? {
        guard let own = readOwn(of: owner) else { return installed }
        guard let installed else { return own }
        return own.holds(installed.last.id) ? own : installed
    }
}
