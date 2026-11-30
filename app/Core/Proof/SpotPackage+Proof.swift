import Foundation

extension SpotPackage {
    public func verdict() throws -> SpotProof.Verdict {
        guard roots.count == 1, let root = roots.first else { throw SpotError.fault("This file holds more than one spot, so no one proof covers it.") }
        guard let proof else { throw SpotError.fault("\(root) holds no proof, so no one signed it.") }
        return try SpotProof(text: proof).check(releaseFiles(in: root))
    }

    public func proving(_ proof: SpotProof) -> SpotPackage {
        var proven = self
        proven.proof = proof.text
        return proven
    }

    public func releaseFiles(in root: String) -> [Release.File] {
        files(in: root).filter { !SpotDigest.isBuilt($0.path) }.map {
            Release.File(path: String($0.path.dropFirst(root.count + 1)), contents: $0.contents, isExecutable: $0.isExecutable)
        }
    }
}
