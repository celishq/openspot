import Foundation

public struct AgentAccess: Sendable {
    private static let shelves = [".claude", ".agents"]

    let skill: AgentSkill
    let codex: CodexConfig
    let links: [URL]

    public init(places: AppPlaces, command: String = SpotPrompt.command()) {
        skill = AgentSkill(places: places, command: command)
        codex = CodexConfig(home: places.home, folder: places.spots.url)
        links = Self.shelves.map { places.home.appendingPathComponent("\($0)/\(Agent.skillsName)/\(AgentSkill.name)") }
    }

    func isOn() -> Bool {
        (!codex.exists() || codex.allows()) && links.allSatisfy(isOurs)
    }

    public func renew() throws {
        if links.contains(where: isOurs) { try skill.write() }
    }

    func set(_ isOn: Bool) throws {
        try isOn ? allow() : forbid()
    }

    private func allow() throws {
        let manager = FileManager.default
        for link in links where destination(of: link) == nil && manager.fileExists(atPath: link.path) {
            throw SpotError.failed(1, "\(link.path) is not from Openspot, so Openspot left it. Move it away, then try again.")
        }
        if codex.exists() { try codex.allow() }
        try skill.write()
        for link in links where !isOurs(link) {
            try manager.createDirectory(at: link.deletingLastPathComponent(), withIntermediateDirectories: true)
            if destination(of: link) != nil { try manager.removeItem(at: link) }
            try manager.createSymbolicLink(atPath: link.path, withDestinationPath: skill.folder.path)
        }
    }

    private func forbid() throws {
        for link in links where isOurs(link) { try FileManager.default.removeItem(at: link) }
        try codex.forbid()
        try skill.remove()
    }

    private func isOurs(_ link: URL) -> Bool {
        destination(of: link) == skill.folder.path
    }

    private func destination(of link: URL) -> String? {
        try? FileManager.default.destinationOfSymbolicLink(atPath: link.path)
    }
}
