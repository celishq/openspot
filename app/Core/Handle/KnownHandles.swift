import Foundation

public struct KnownHandles: Sendable {
    static let fileName = "handle"

    public let url: URL

    public func read(_ account: String) -> String? {
        (try? String(contentsOf: file(of: account), encoding: .utf8)).flatMap { AccountHandle($0)?.text }
    }

    public func refresh(_ account: String, from index: HandleIndex, chains: KnownChains? = nil) async {
        guard let (handle, chain) = await index.lookup(account) else { return }
        if let chain { _ = try? chains?.newest(chain) }
        guard read(account) != handle else { return }
        let file = file(of: account)
        guard let handle else {
            try? FileManager.default.removeItem(at: file)
            return
        }
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? Data(handle.utf8).write(to: file, options: .atomic)
    }

    private func file(of account: String) -> URL {
        url.appendingPathComponent(account, isDirectory: true).appendingPathComponent(Self.fileName)
    }
}
