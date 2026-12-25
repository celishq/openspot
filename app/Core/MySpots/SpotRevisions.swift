import Foundation
import Synchronization

final class SpotRevisions: Sendable {
    static let kept = SpotRevisions()
    private static let limit = 512
    private static let keys: [URLResourceKey] = [.isDirectoryKey, .fileSizeKey, .contentModificationDateKey, .isExecutableKey]

    struct Files {
        let files: SpotDigest
        let proof: SpotProof?
    }

    private struct Entry {
        let stamp: [String]
        var files: Files?
        var revision: SpotRevision?
    }

    private let entries = Mutex<[String: Entry]>([:])

    func files(of spot: URL) throws -> Files {
        let stamp = try Self.stamp(of: spot)
        if let files = entry(spot, stamp: stamp)?.files { return files }
        let proof = SpotProof(installedIn: spot)
        let own = try SpotRevision.files(of: spot)
        let files = Files(files: try proof.map { try own.naming(id: $0.last.spot, in: spot) } ?? own, proof: proof)
        keep(spot, stamp: stamp) { $0.files = files }
        return files
    }

    func revision(of spot: URL) throws -> SpotRevision {
        let stamp = try Self.stamp(of: spot)
        if let revision = entry(spot, stamp: stamp)?.revision { return revision }
        let revision = try SpotRevision(of: spot)
        keep(spot, stamp: stamp) { $0.revision = revision }
        return revision
    }

    private func entry(_ spot: URL, stamp: [String]) -> Entry? {
        entries.withLock { entries in
            guard let entry = entries[spot.path] else { return nil }
            guard entry.stamp == stamp else {
                entries[spot.path] = nil
                return nil
            }
            return entry
        }
    }

    private func keep(_ spot: URL, stamp: [String], _ change: (inout Entry) -> Void) {
        entries.withLock { entries in
            if entries.count >= Self.limit, entries[spot.path] == nil { entries.removeAll() }
            var entry = entries[spot.path].flatMap { $0.stamp == stamp ? $0 : nil } ?? Entry(stamp: stamp)
            change(&entry)
            entries[spot.path] = entry
        }
    }

    private static func stamp(of spot: URL) throws -> [String] {
        guard let walk = FileManager.default.enumerator(at: spot, includingPropertiesForKeys: keys) else { throw CocoaError(.fileReadNoSuchFile) }
        var lines: [String] = []
        for case let url as URL in walk {
            let values = try url.resourceValues(forKeys: Set(keys))
            guard values.isDirectory != true else { continue }
            let changed = values.contentModificationDate?.timeIntervalSinceReferenceDate ?? 0
            lines.append("\(url.path)\n\(values.fileSize ?? 0)\n\(changed)\n\(values.isExecutable ?? false)")
        }
        return lines.sorted()
    }
}
