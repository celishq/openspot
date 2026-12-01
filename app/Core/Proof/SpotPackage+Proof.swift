import Foundation

extension SpotPackage {
    public func checkedProof() throws -> SpotProof {
        guard roots.count == 1, let root = roots.first else { throw SpotError.fault("This file holds more than one spot, so no one proof covers it.") }
        guard let proof else { throw SpotError.fault("\(root) holds no proof, so no one signed it.") }
        let parsed = try SpotProof(text: proof)
        try parsed.check(releaseFiles(in: root))
        return parsed
    }

    public func proving(_ proof: SpotProof) -> SpotPackage {
        var proven = self
        proven.proof = proof.text
        return proven
    }

    public var releaseFiles: [Release.File] {
        roots.first.map(releaseFiles(in:)) ?? []
    }

    public func releaseFiles(in root: String) -> [Release.File] {
        files(in: root).filter { !SpotDigest.isBuilt($0.path) }.map {
            Release.File(path: String($0.path.dropFirst(root.count + 1)), contents: $0.contents, isExecutable: $0.isExecutable)
        }
    }
}
