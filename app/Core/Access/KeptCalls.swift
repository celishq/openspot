import Foundation

final class KeptCalls: @unchecked Sendable {
    static let shared = KeptCalls()

    private let calls = StampedCache<[[String]]>(limit: 1024)
    private let listed = StampedCache<[String]>(limit: 1024)
    private let counted = NSLock()
    private var parsed = 0

    var parses: Int {
        counted.withLock { parsed }
    }

    func read(_ spot: Spot) -> [[String]] {
        ([spot.url.path] + spot.views.values.sorted() + sources(of: spot)).flatMap(read)
    }

    private func sources(of spot: Spot) -> [String] {
        let folder = spot.url.deletingLastPathComponent()
        let stamp = spot.sources.flatMap { FileStamp.readContent(at: folder.appendingPathComponent($0).path) }
        return listed.value(of: spot.url.path, stamp: stamp) {
            SwiftProgram.paths(named: spot.sources, beside: spot.url).map { folder.appendingPathComponent($0).path }
        }
    }

    private func read(_ path: String) -> [[String]] {
        calls.value(of: path, stamp: FileStamp.readContent(at: path)) {
            counted.withLock { parsed += 1 }
            return (try? String(contentsOfFile: path, encoding: .utf8)).map(WrittenCalls.calls) ?? []
        }
    }
}
