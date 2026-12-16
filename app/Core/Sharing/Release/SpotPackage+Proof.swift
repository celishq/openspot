import Foundation

extension SpotPackage {
    public func checkedProof(by chains: KnownChains? = nil) throws -> SpotProof {
        guard roots.count == 1, let root = roots.first else { throw SpotError.fault("This file holds more than one spot, so no one proof covers it.") }
        guard let found = proof else { throw SpotError.fault("\(root) holds no proof, so no one signed it.") }
        let proof = try chains.map(found.checked(by:)) ?? found
        try proof.check(releaseFiles(in: root))
        return proof
    }

    public func proving(_ proof: SpotProof) -> SpotPackage {
        var proven = self
        proven.proof = proof
        return proven
    }

    public var releaseFiles: [Release.File] {
        roots.first.map(releaseFiles(in:)) ?? []
    }

    public func releaseFiles(in root: String) -> [Release.File] {
        files(in: root).map {
            Release.File(path: String($0.path.dropFirst(root.count + 1)), contents: $0.contents, isExecutable: $0.isExecutable)
        }
    }
}
