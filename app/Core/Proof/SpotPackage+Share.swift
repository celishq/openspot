import Foundation
import Security

extension SpotPackage {
    static let idLength = 10

    public static func spotID(in folder: URL) throws -> String {
        if let id = Manifest(folder: folder).id { return id }
        var bytes = [UInt8](repeating: 0, count: 8)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        let id = String(ZBase32.encode(Data(bytes)).prefix(idLength))
        let file = folder.appendingPathComponent(Manifest.fileName)
        let text = (try? String(contentsOf: file, encoding: .utf8)) ?? ""
        try Data("id = \"\(id)\"\n\(text)".utf8).write(to: file, options: .atomic)
        return id
    }

    public func sharing(only listed: [String]?) throws -> SpotPackage {
        guard let listed, let root = roots.first else { return self }
        let kept = files.filter { file in
            let path = String(file.path.dropFirst(root.count + 1))
            return path == Manifest.fileName || listed.contains { path == $0 || path.hasPrefix($0.hasSuffix("/") ? $0 : "\($0)/") }
        }
        return try SpotPackage(files: kept)
    }

    public func isProven(by proof: SpotProof) -> Bool {
        guard let root = roots.first else { return false }
        return Set(releaseFiles(in: root)) == proof.last.files
    }

    public func signed(spot: String, over base: SpotProof?, by account: AccountChain, key: AccountKey, handle: String?, at date: Date = Date()) throws -> SpotProof {
        guard let root = roots.first else { throw SpotError.fault("This file holds no spot.") }
        let version = (base?.releases.filter { $0.account == account.id }.count ?? 0) + 1
        let release = try Release.sign(
            releaseFiles(in: root), spot: spot, version: version, account: account.id, handle: handle, parent: base?.last.id,
            readme: text(of: SpotReadme.name, in: root) ?? "", by: key, at: date
        )
        return try base?.adding(release, by: account) ?? SpotProof(accounts: [account], releases: [release])
    }

    public func proving(_ proof: SpotProof, blob: (String) -> Data?) -> SpotPackage {
        var proven = proving(proof)
        let current = Set(proof.last.files.map(\.hash))
        proven.blobs = Dictionary(uniqueKeysWithValues: proof.hashes.subtracting(current).compactMap { hash in blob(hash).map { (hash, $0) } })
        return proven
    }
}
