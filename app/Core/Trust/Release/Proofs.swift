import Foundation

public struct Proofs: Sendable {
    static let accountsName = "accounts"
    static let spotsName = "spots"

    public let url: URL

    public func read(account: String, spot: String) -> SpotProof? {
        (try? String(contentsOf: file(account: account, spot: spot), encoding: .utf8)).flatMap { try? SpotProof(text: $0) }
    }

    public func read(of account: String) -> [SpotProof] {
        let folder = spots(of: account)
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        return names.compactMap { name in
            (try? String(contentsOf: folder.appendingPathComponent(name), encoding: .utf8)).flatMap { try? SpotProof(text: $0) }
        }
    }

    public func read(spot: String) -> [SpotProof] {
        let accounts = (try? FileManager.default.contentsOfDirectory(atPath: url.appendingPathComponent(Self.accountsName).path)) ?? []
        return accounts.compactMap { read(account: $0, spot: spot) }.sorted { $0.last.event.createdAt > $1.last.event.createdAt }
    }

    public func keep(_ proof: SpotProof) throws {
        let file = file(account: proof.last.account, spot: proof.last.spot)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(proof.text.utf8).write(to: file, options: .atomic)
    }

    public func keepBlobs(_ contents: [Data]) throws {
        try FileManager.default.createDirectory(at: blobs, withIntermediateDirectories: true)
        for data in contents {
            let place = blobs.appendingPathComponent(BLAKE3.name(of: data))
            if !FileManager.default.fileExists(atPath: place.path) { try data.write(to: place, options: .atomic) }
        }
    }

    public func readBlob(_ hash: String) -> Data? {
        (try? Data(contentsOf: blobs.appendingPathComponent(hash))).flatMap { BLAKE3.name(of: $0) == hash ? $0 : nil }
    }

    public func keepChops(of proof: SpotProof, blob: (String) -> Data?) {
        for author in proof.authors() {
            guard let hash = proof.chop(of: author.account) else { continue }
            let folder = chop(of: author.account)
            let isOwn = FileManager.default.fileExists(atPath: folder.path) && !ChopFiles.isTravelled(folder)
            guard !isOwn else { continue }
            _ = ChopFiles.write(hash, blob: blob, to: folder)
        }
    }

    func chop(of account: String) -> URL {
        self.account(account).appendingPathComponent(ChopFolder.folderName, isDirectory: true)
    }

    func account(_ id: String) -> URL {
        url.appendingPathComponent(Self.accountsName, isDirectory: true).appendingPathComponent(id, isDirectory: true)
    }

    private var blobs: URL {
        url.appendingPathComponent(SpotProof.blobsName, isDirectory: true)
    }

    private func spots(of account: String) -> URL {
        self.account(account).appendingPathComponent(Self.spotsName, isDirectory: true)
    }

    private func file(account: String, spot: String) -> URL {
        spots(of: account).appendingPathComponent("\(spot).jsonl")
    }
}
