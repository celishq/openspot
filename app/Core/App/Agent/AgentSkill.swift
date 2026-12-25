import Foundation

public struct AgentSkill: Equatable, Sendable {
    static let name = "openspot"

    let folders: [URL]
    let target: URL

    public init(home: URL = FileManager.default.homeDirectoryForCurrentUser, target: URL) {
        folders = [".claude/skills", ".agents/skills"].map { home.appendingPathComponent($0, isDirectory: true) }
        self.target = target
    }

    private var links: [URL] {
        folders.map { $0.appendingPathComponent(Self.name) }
    }

    func isLinked() -> Bool {
        links.allSatisfy { destination(of: $0) == target.path }
    }

    func set(_ isOn: Bool) throws {
        let manager = FileManager.default
        guard isOn else {
            for link in links where destination(of: link) == target.path { try manager.removeItem(at: link) }
            return
        }
        for link in links where destination(of: link) == nil && manager.fileExists(atPath: link.path) {
            throw SpotError.failed(1, "\(link.path) is not from Openspot, so Openspot left it. Move it away, then try again.")
        }
        for link in links where destination(of: link) != target.path {
            try manager.createDirectory(at: link.deletingLastPathComponent(), withIntermediateDirectories: true)
            if destination(of: link) != nil { try manager.removeItem(at: link) }
            try manager.createSymbolicLink(atPath: link.path, withDestinationPath: target.path)
        }
    }

    private func destination(of link: URL) -> String? {
        try? FileManager.default.destinationOfSymbolicLink(atPath: link.path)
    }
}
