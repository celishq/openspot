import XCTest
@testable import OpenspotCore

final class AgentSkillTests: XCTestCase {
    private var home: URL!

    private var target: URL { home.appendingPathComponent("Openspot.app/Contents/Resources/Skills/openspot") }
    private var skill: AgentSkill { AgentSkill(home: home, spots: home.appendingPathComponent("spots"), target: target) }
    private var links: [URL] { [".claude/skills/openspot", ".agents/skills/openspot"].map { home.appendingPathComponent($0) } }

    override func setUpWithError() throws {
        home = try temporaryFolder()
    }

    private func destinations() -> [String?] {
        links.map { try? FileManager.default.destinationOfSymbolicLink(atPath: $0.path) }
    }

    func testOnLinksTheSkillWhereEachAgentLooksAndOffRemovesTheLinks() throws {
        XCTAssertFalse(skill.isOn())

        try skill.set(true)
        try skill.set(true)

        XCTAssertEqual(destinations(), [target.path, target.path])
        XCTAssertTrue(skill.isOn())

        try skill.set(false)

        XCTAssertEqual(destinations(), [nil, nil])
        XCTAssertFalse(skill.isOn())
    }

    func testOnLetsCodexWriteToTheSpotsFolderWhenTheMacHasCodex() throws {
        let config = home.appendingPathComponent(".codex/config.toml")
        try FileManager.default.createDirectory(at: config.deletingLastPathComponent(), withIntermediateDirectories: true)
        try "model = \"x\"\n".write(to: config, atomically: true, encoding: .utf8)
        XCTAssertFalse(skill.isOn())

        try skill.set(true)

        XCTAssertEqual(try String(contentsOf: config, encoding: .utf8), "model = \"x\"\n\n[sandbox_workspace_write]\nwritable_roots = [\"\(home.path)/spots\"]\n")
        XCTAssertTrue(skill.isOn())

        try skill.set(false)

        XCTAssertEqual(try String(contentsOf: config, encoding: .utf8), "model = \"x\"\n")
    }

    func testOnPointsALinkOfAMovedAppAtThisOne() throws {
        try FileManager.default.createDirectory(at: links[0].deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(atPath: links[0].path, withDestinationPath: "/Gone/Openspot.app/skill")
        XCTAssertFalse(skill.isOn())

        try skill.set(true)

        XCTAssertEqual(destinations(), [target.path, target.path])
    }

    func testASkillOfThePersonWithTheSameNameStaysAndNothingIsLinked() throws {
        let own = links[1].appendingPathComponent("SKILL.md")
        try FileManager.default.createDirectory(at: links[1], withIntermediateDirectories: true)
        try "mine".write(to: own, atomically: true, encoding: .utf8)

        XCTAssertThrowsError(try skill.set(true)) { error in
            XCTAssertEqual((error as? SpotError)?.reason, "\(links[1].path) is not from Openspot, so Openspot left it. Move it away, then try again.")
        }
        try skill.set(false)

        XCTAssertEqual(destinations(), [nil, nil])
        XCTAssertEqual(try String(contentsOf: own, encoding: .utf8), "mine")
    }

    func testTheSettingTurnsTheSkillOnAndTheStatusSaysSo() async throws {
        let mac = Mac(skill: { [skill] in skill })
        let api = CommandAPI(mac: mac, places: .test())
        func answer(_ arguments: [String]) async throws -> CommandAnswer {
            let call = try XCTUnwrap(CommandLineCall(arguments: arguments, environment: [:]))
            return await (try XCTUnwrap(api.work(for: call, request: .test(arguments, in: [:]))))()
        }

        let set = try await answer(["setting", "set", "--spot", "openspot", "agent-skill", "true"])
        let status = try await answer(["app", "status"])

        XCTAssertEqual(set.code, 0, set.errors)
        XCTAssertTrue(skill.isOn())
        XCTAssertEqual(TextBlock.blocks(in: status.output).first?.value("agent-skill"), "true")
    }

    func testTheSkillTheAppShipsIsNamedAsItsFolderAndNamesOnlyRealCommands() throws {
        let doc = try RepoDoc("app/Skills/openspot/SKILL.md")
        let head = doc.text.components(separatedBy: "---\n")[1]
        let commands = RepoDoc.matches("`(openspot [^`]+)`", in: doc.prose).map { $0[1] }

        XCTAssertTrue(head.contains("name: \(AgentSkill.name)\n"), head)
        XCTAssertLessThan(try XCTUnwrap(head.components(separatedBy: "\n").first { $0.hasPrefix("description: ") }).count, 1024)
        XCTAssertEqual(commands.count, 3)
        for command in commands {
            let words = command.replacingOccurrences(of: "\"?<[^>]*>\"?", with: "x", options: .regularExpression).split(separator: " ").dropFirst().map(String.init)
            let call = CommandLineCall(arguments: words, environment: [:])
            XCTAssertNotNil(call, command)
            XCTAssertFalse(call?.value is CallFault, command)
        }
    }
}
