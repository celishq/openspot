import Foundation

public struct KnownHandles: Sendable {
    public let url: URL

    public func read() -> [String: String] {
        (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode([String: String].self, from: $0) } ?? [:]
    }

    public func refresh(_ account: String, from index: HandleIndex) async {
        let handle = await index.handle(of: account)
        var known = read()
        guard known[account] != handle else { return }
        known[account] = handle
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(known).write(to: url, options: .atomic)
    }
}
