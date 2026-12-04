import Foundation

extension SpotPackage {
    static let idLength = 10

    public func sharing(only listed: [String]?) throws -> SpotPackage {
        guard let listed, let root = roots.first else { return self }
        let kept = files.filter { file in
            let path = String(file.path.dropFirst(root.count + 1))
            return path == Manifest.fileName || listed.contains { path == $0 || path.hasPrefix($0.hasSuffix("/") ? $0 : "\($0)/") }
        }
        return try SpotPackage(files: kept)
    }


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
