import Foundation

public struct KnownHandles: Sendable {
    static let fileName = "handle"

    public let url: URL

    public func read(_ account: String) -> String? {
        (try? String(contentsOf: file(of: account), encoding: .utf8)).flatMap { AccountHandle($0)?.text }
    }

    public func refresh(_ account: String, handle: String?, from registries: [HandleRegistry], chains: KnownChains? = nil) async {
        let parsed = handle.flatMap { AccountHandle($0) }
        guard let parsed, let registry = registries.first(where: { $0.domain == parsed.domain }) else { return forget(account) }
        switch await registry.entry(named: parsed.name) {
        case .entry(let found, let chain?) where found == parsed.text && chain.id == account:
            _ = try? chains?.newest(chain)
            keep(found, of: account)
        case .unreachable: return
        default: forget(account)
        }
    }

    private func keep(_ handle: String, of account: String) {
        guard read(account) != handle else { return }
        let file = file(of: account)
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? Data(handle.utf8).write(to: file, options: .atomic)
    }

    private func forget(_ account: String) {
        guard read(account) != nil else { return }
        try? FileManager.default.removeItem(at: file(of: account))
    }

    private func file(of account: String) -> URL {
        url.appendingPathComponent(account, isDirectory: true).appendingPathComponent(Self.fileName)
    }
}
