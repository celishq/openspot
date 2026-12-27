import Foundation

extension RelayStore {
    static func programs(of release: StoreRelease) -> [String] {
        release.last.files.filter { $0.isExecutable || ($0.path as NSString).pathExtension == SpotFile.inlineExtension }.map(\.path)
    }

    static func holdsPrograms(of release: StoreRelease, in place: URL) -> Bool {
        programs(of: release).allSatisfy { FileManager.default.fileExists(atPath: place.appendingPathComponent($0).path) }
    }

    static func writeCard(of release: StoreRelease, to place: URL, from server: BlobServer) async throws {
        let named = Dictionary(release.last.files.map { ($0.path, $0) }) { first, _ in first }
        var files = [Manifest.fileName: Data(release.manifestText.utf8), SpotProof.folder + "/" + SpotProof.fileName: Data(release.proof.text.utf8)]
        let readme = Data(release.last.readme.utf8)
        if named[Readme.name]?.hash == FileHash.name(of: readme) { files[Readme.name] = readme }
        let pictures = release.last.readme.matches(of: #/!\[[^\]]*\]\(([^)\s]+)\)/#).map { String($0.1) }
        for path in Set(pictures) {
            guard let file = named[path], let data = try? await blob(file.hash, from: server) else { continue }
            files[path] = data
        }
        for path in programs(of: release) where files[path] == nil { files[path] = Data() }
        for (path, data) in files where SpotPackage.isSafe(entry: path) {
            let url = place.appendingPathComponent(path)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: url)
            try FileManager.default.setAttributes([.posixPermissions: named[path]?.isExecutable == true ? 0o755 : 0o644], ofItemAtPath: url.path)
        }
    }
}
