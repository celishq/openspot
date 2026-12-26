import XCTest
@testable import OpenspotCore

final class AgentAccessTests: XCTestCase {
    private static let command = "/Apps/Openspot Nightly.app/Contents/Helpers/openspot"

    private var home: URL!
    private var places: AppPlaces!

    private var access: AgentAccess { AgentAccess(places: places, command: Self.command) }
    private var links: [URL] { [".claude/skills/openspot", ".agents/skills/openspot"].map { home.appendingPathComponent($0) } }
    private var skill: String { home.appendingPathComponent("config/skills/openspot").path }

    override func setUpWithError() throws {
        home = try temporaryFolder()
        places = .test(in: home)
    }

    private func destinations() -> [String?] {
        links.map { try? FileManager.default.destinationOfSymbolicLink(atPath: $0.path) }
    }

    private func read(_ path: String) throws -> String {
        try String(contentsOf: home.appendingPathComponent(path), encoding: .utf8)
    }

    private func write(_ text: String, at path: String) throws {
        let file = home.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: file, atomically: true, encoding: .utf8)
    }

    func testOnLinksTheSkillWhereEachAgentLooksAndOffLeavesNothing() throws {
        XCTAssertFalse(access.isOn())

        try access.set(true)
        try access.set(true)

        XCTAssertEqual(destinations(), [skill, skill])
        XCTAssertEqual(try read(".claude/skills/openspot/SKILL.md"), access.skill.text)
        XCTAssertTrue(access.isOn())

        try access.set(false)

        XCTAssertEqual(destinations(), [nil, nil])
        XCTAssertFalse(FileManager.default.fileExists(atPath: skill))
        XCTAssertFalse(access.isOn())
    }

    func testOnLetsCodexWriteToTheSpotsFolderWhenTheMacHasCodex() throws {
        try write("model = \"x\"\n", at: ".codex/config.toml")
        XCTAssertFalse(access.isOn())

        try access.set(true)

        XCTAssertEqual(try read(".codex/config.toml"), "model = \"x\"\n\n[sandbox_workspace_write]\nwritable_roots = [\"\(places.spots.url.path)\"]\n")
        XCTAssertTrue(access.isOn())

        try access.set(false)

        XCTAssertEqual(try read(".codex/config.toml"), "model = \"x\"\n")
    }

    func testOnTakesTheLinkOfAnotherCopyOfOpenspot() throws {
        try FileManager.default.createDirectory(at: links[0].deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(atPath: links[0].path, withDestinationPath: "/Gone/skills/openspot")
        XCTAssertFalse(access.isOn())

        try access.set(true)

        XCTAssertEqual(destinations(), [skill, skill])
    }

    func testASkillOfThePersonWithTheSameNameStaysAndNothingIsLinked() throws {
        try write("mine", at: ".agents/skills/openspot/SKILL.md")

        XCTAssertThrowsError(try access.set(true)) { error in
            XCTAssertEqual((error as? SpotError)?.reason, "\(links[1].path) is not from Openspot, so Openspot left it. Move it away, then try again.")
        }
        try access.set(false)

        XCTAssertEqual(destinations(), [nil, nil])
        XCTAssertEqual(try read(".agents/skills/openspot/SKILL.md"), "mine")
    }

    func testALaunchWritesTheSkillAgainOnlyWhileItIsOn() throws {
        try access.renew()
        XCTAssertFalse(FileManager.default.fileExists(atPath: skill))
        try AgentAccess(places: places, command: "/Old/openspot").set(true)

        try access.renew()

        XCTAssertEqual(try read(".claude/skills/openspot/SKILL.md"), access.skill.text)
    }

    func testTheSettingTurnsItOnAndTheStatusSaysSo() async throws {
        let api = CommandAPI(mac: Mac(), places: places)
        func answer(_ arguments: [String]) async throws -> CommandAnswer {
            let call = try XCTUnwrap(CommandLineCall(arguments: arguments, environment: [:]))
            return await (try XCTUnwrap(api.work(for: call, request: .test(arguments, in: [:]))))()
        }

        let set = try await answer(["setting", "set", "--spot", "openspot", "agent-access", "true"])
        let status = try await answer(["app", "status"])

        XCTAssertEqual(set.code, 0, set.errors)
        XCTAssertTrue(access.isOn())
        XCTAssertEqual(TextBlock.blocks(in: status.output).first?.value("agent-access"), "true")
    }

    func testTheSkillNamesTheAppThatWroteItAndOnlyRealCommands() throws {
        let text = access.skill.text
        let parts = text.components(separatedBy: "---\n")
        let commands = RepoDoc.matches("`\"\(Self.command)\" ([^`]+)`", in: parts[2]).map { $0[1] }

        XCTAssertTrue(parts[1].hasPrefix("name: openspot\ndescription: "))
        XCTAssertLessThan(try XCTUnwrap(parts[1].components(separatedBy: "\n").first { $0.hasPrefix("description: ") }).count, 1024)
        XCTAssertTrue(parts[1].contains("  - Edit(/\(places.spots.url.path)/**)\n"), parts[1])
        XCTAssertTrue(parts[1].contains("  - Read(/\(places.checks.path)/**)\n"), parts[1])
        XCTAssertTrue(parts[1].contains("  - Bash(\"\(Self.command)\" check spot *)\n"), parts[1])
        XCTAssertFalse(text.contains("/Applications/"))
        XCTAssertEqual(commands.count, 3)
        for command in commands {
            let words = command.replacingOccurrences(of: "\"?<[^>]*>\"?", with: "x", options: .regularExpression).split(separator: " ").map(String.init)
            let call = CommandLineCall(arguments: words, environment: [:])
            XCTAssertNotNil(call, command)
            XCTAssertFalse(call?.value is CallFault, command)
        }
    }

    func testAnAgentIsFoundByWhatItKeepsAndNotByTheSkillOfOpenspot() throws {
        try access.set(true)
        XCTAssertEqual(Agent.found(in: home), [])

        try write("{}", at: ".claude/settings.json")
        try write("", at: ".codex/config.toml")

        XCTAssertEqual(Agent.found(in: home), [.claude, .codex])
        XCTAssertEqual(Agent.allCases.compactMap(\.logo).count, Agent.allCases.count)
    }
}
