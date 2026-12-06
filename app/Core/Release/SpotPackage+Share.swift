import Foundation

extension SpotPackage {

    public func signed(spot: String, over base: SpotProof?, by account: AccountChain, key: AccountKey, handle: String?, chop: String? = nil, at date: Date = Date()) throws -> SpotProof {
        guard let root = roots.first else { throw SpotError.fault("This file holds no spot.") }
        let version = (base?.releases.count ?? 0) + 1
        let release = try Release.sign(
            releaseFiles(in: root), spot: spot, version: version, account: account.id, handle: handle, parent: base?.last.id,
            readme: text(of: Readme.name, in: root) ?? "", chop: chop, by: key, at: date
        )
        return try base?.adding(release, by: account) ?? SpotProof(accounts: [account], releases: [release])
    }

    public func proving(_ proof: SpotProof, blob: (String) -> Data?) -> SpotPackage {
        var proven = proving(proof)
        let current = Set(proof.last.files.map(\.hash))
        var blobs = Dictionary(uniqueKeysWithValues: proof.hashes.subtracting(current).compactMap { hash in blob(hash).map { (hash, $0) } })
        for chop in proof.releases.compactMap(\.chop) {
            for hash in blobs[chop].flatMap(ChopFiles.init(json:))?.blobHashes ?? [] { blobs[hash] = blob(hash) }
        }
        proven.blobs = blobs
        return proven
    }
}
