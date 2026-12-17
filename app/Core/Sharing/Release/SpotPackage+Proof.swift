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

    public func changedSources(since release: Release) -> [String] {
        let program = builtProgram
        let sources = { (files: [Release.File]) in SpotDigest(files).written.files.filter { $0.path != program } }
        return Set(sources(releaseFiles).symmetricDifference(sources(Array(release.files))).map(\.path)).sorted()
    }

    func holdingProgram(of release: Release, blob: (String) -> Data?) throws -> SpotPackage {
        guard let program = builtProgram, let root = roots.first, changedSources(since: release).isEmpty,
              let signed = release.files.first(where: { $0.path == program }), let contents = blob(signed.hash) else { return self }
        let path = "\(root)/\(program)"
        return try SpotPackage(files: files.map { $0.path == path ? File(path: path, isExecutable: signed.isExecutable, contents: contents) : $0 })
    }

    private var builtProgram: String? {
        guard let root = roots.first, let text = text(of: Manifest.fileName, in: root) else { return nil }
        let manifest = Manifest(text: text, folder: root)
        return manifest.build == nil ? nil : manifest.main
    }
}
