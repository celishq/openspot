import Foundation
import Synchronization

public struct SpotDigest: Hashable, Sendable {
    static let walks = Mutex<[String: Int]>([:])

    public let files: Set<Release.File>

    public init(_ files: [Release.File]) {
        self.files = Set(files)
    }

    public init(_ files: [SpotPackage.File]) {
        self.init(files.map { Release.File(path: $0.path, contents: $0.contents, isExecutable: $0.isExecutable) })
    }

    public init(walking paths: [String], in folder: URL) throws {
        Self.walks.withLock { $0[folder.path, default: 0] += 1 }
        var files: [Release.File] = []
        for path in paths {
            let top = folder.appendingPathComponent(path)
            let inner = FileManager.default.enumerator(atPath: top.path).map { $0.compactMap { $0 as? String } } ?? []
            for relative in [""] + inner {
                let url = relative.isEmpty ? top : top.appendingPathComponent(relative)
                let name = relative.isEmpty ? path : "\(path)/\(relative)"
                var isFolder: ObjCBool = false
                guard !name.split(separator: "/").contains(where: { $0.hasPrefix(".") }),
                      FileManager.default.fileExists(atPath: url.path, isDirectory: &isFolder), !isFolder.boolValue else { continue }
                files.append(Release.File(path: name, contents: try Data(contentsOf: url), isExecutable: FileManager.default.isProgram(atPath: url.path)))
            }
        }
        self.init(files)
    }

    init(ofSpot folder: URL) throws {
        try self.init(walking: [folder.lastPathComponent], in: folder.deletingLastPathComponent())
    }

    public var sorted: [Release.File] {
        files.sorted { $0.path < $1.path }
    }

    public var written: SpotDigest {
        SpotDigest(Array(files).filter { !Self.isBuilt($0.path) })
    }

    func naming(id: String, in spot: URL) throws -> SpotDigest {
        guard let old = Manifest(folder: spot).id, old != id, let file = files.first(where: { $0.path == Manifest.fileName }) else { return self }
        let text = try String(contentsOf: spot.appendingPathComponent(Manifest.fileName), encoding: .utf8)
        let named = Release.File(path: file.path, contents: Data(Manifest.text(text, naming: id).utf8), isExecutable: file.isExecutable)
        return SpotDigest(Array(files.subtracting([file])) + [named])
    }

    func isCopy(of release: Set<Release.File>) -> Bool {
        let named = Set(release.map(\.path))
        let found = files.filter { named.contains($0.path) || !Self.isBuilt($0.path) }
        return found.isSubset(of: release) && release.subtracting(found).allSatisfy { Self.isBuilt($0.path) }
    }

    static func isBuilt(_ path: String) -> Bool {
        ViewLibrary.isLibrary(path)
    }

    public var hash: String {
        let lines = sorted.map { "\($0.path)\n\($0.hash)\n\($0.size)\n\($0.isExecutable)\n" }.joined()
        return FileHash.hex(of: Data(lines.utf8))
    }
}
