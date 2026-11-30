import Foundation

final class KeptCalls: @unchecked Sendable {
    static let shared = KeptCalls()

    private let limit = 1024
    private let lock = NSLock()
    private var kept: [String: (stamp: [Int], calls: [[String]])] = [:]
    private var listed: [String: (stamp: [Int], paths: [String])] = [:]
    private(set) var parses = 0

    func read(_ spot: Spot) -> [[String]] {
        ([spot.url.path] + spot.views.values.sorted() + sources(of: spot)).flatMap(read)
    }

    private func sources(of spot: Spot) -> [String] {
        let folder = spot.url.deletingLastPathComponent()
        let stamp = spot.sources.flatMap { Self.stamp(of: folder.appendingPathComponent($0).path) }
        return lock.withLock {
            if let found = listed[spot.url.path], found.stamp == stamp { return found.paths }
            let paths = SwiftProgram.paths(named: spot.sources, beside: spot.url).map { folder.appendingPathComponent($0).path }
            if listed.count >= limit { listed.removeAll() }
            listed[spot.url.path] = (stamp, paths)
            return paths
        }
    }

    private func read(_ path: String) -> [[String]] {
        let stamp = Self.stamp(of: path)
        return lock.withLock {
            if let found = kept[path], found.stamp == stamp { return found.calls }
            let calls = (try? String(contentsOfFile: path, encoding: .utf8)).map(WrittenCalls.calls) ?? []
            parses += 1
            if kept.count >= limit { kept.removeAll() }
            kept[path] = (stamp, calls)
            return calls
        }
    }

    private static func stamp(of path: String) -> [Int] {
        var info = stat()
        guard stat(path, &info) == 0 else { return [-1] }
        return [info.st_mtimespec.tv_sec, info.st_mtimespec.tv_nsec, Int(info.st_size), Int(info.st_ino)]
    }
}
