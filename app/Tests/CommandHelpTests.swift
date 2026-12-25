import XCTest
@testable import OpenspotCore

final class CommandHelpTests: XCTestCase {
    private var folder: URL!
    private var api: CommandAPI!

    override func setUpWithError() throws {
        folder = try temporaryFolder()
        try "# Show a list\n\nPrint rows.\n\n```sh\n# title=List\n## not a topic\n```\n\n## Rows\n\nOne per item.\n\n# Add buttons\n\nPrint buttons.\n"
            .write(to: folder.appendingPathComponent("DOCS.md"), atomically: true, encoding: .utf8)
        api = CommandAPI(mac: Mac(guide: folder.appendingPathComponent("DOCS.md")), places: .test(["OPENSPOT_CONFIG": folder.path]))
    }

    private func answer(_ arguments: [String]) async throws -> CommandAnswer {
        try await XCTUnwrap(api.work(for: .test(arguments)))()
    }

    func testANounWithNoVerbPrintsOnlyItsOwnVerbsWithCode2() async throws {
        let answer = try await answer(["spot"])

        XCTAssertTrue(answer.errors.hasPrefix("openspot cannot do this: spot\n`openspot spot` needs a verb.\n\nUsage: openspot spot <verb>\n\n  new\n"), answer.errors)
        XCTAssertTrue(answer.errors.contains("\n  run\n"))
        XCTAssertFalse(answer.errors.contains("clipboard"))
        XCTAssertEqual(answer.code, 2)
    }

    func testAVerbWithWrongWordsPrintsOnlyThatVerb() async throws {
        let answer = try await answer(["spot", "run"])

        XCTAssertEqual(answer.errors, "openspot cannot do this: spot run\n\nUsage: openspot spot run <id> [call] [--dry-run] [value]...\nRun `openspot help spot run` for more.\n")
        XCTAssertEqual(answer.code, 2)
    }

    func testAWordCloseToANounOrAVerbNamesTheCommandItMeant() async throws {
        let noun = try await answer(["spots", "list"])
        let verb = try await answer(["spot", "lst"])
        let far = try await answer(["xyzzy"])

        XCTAssertTrue(noun.errors.hasPrefix("openspot cannot do this: spots list\nDid you mean `openspot spot list`?\n\nUsage: openspot spot <verb>\n"), noun.errors)
        XCTAssertTrue(verb.errors.hasPrefix("openspot cannot do this: spot lst\nDid you mean `openspot spot list`?\n\n"), verb.errors)
        XCTAssertEqual(far.errors, "openspot cannot do this: xyzzy\nRun `openspot help` to see each command.\n")
        XCTAssertEqual(far.code, 2)
    }

    func testHelpAfterANounOrAVerbPrintsItsHelp() async throws {
        let noun = try await answer(["spot", "--help"])
        let verb = try await answer(["spot", "run", "--help"])
        let short = try await answer(["clipboard", "copy", "-h"])

        XCTAssertTrue(noun.output.hasPrefix("Usage: openspot spot <verb>\n\n  new\n"), noun.output)
        XCTAssertTrue(noun.output.contains("\n  run\n"))
        XCTAssertEqual(verb.output, "Usage: openspot spot run <id> [call] [--dry-run] [value]...\n")
        XCTAssertEqual(short.output, "Usage: openspot clipboard copy [file]... [--text <words>] [--secret]\n")
        XCTAssertEqual([noun.code, verb.code, short.code], [0, 0, 0])
    }

    func testHelpOfANounPrintsItsVerbsThenItsGuide() {
        XCTAssertEqual(CommandLineCall(arguments: ["help", "spot"])?.value as? HelpCall, .verbs("spot", verb: []))
        XCTAssertEqual(CommandLineCall(arguments: ["help", "screen"])?.value as? HelpCall, .verbs("screen", verb: []))
        XCTAssertEqual(CommandLineCall(arguments: ["help", "spot", "run"])?.value as? HelpCall, .verbs("spot", verb: ["run"]))
    }

    func testTheVersionNeedsNoApp() async throws {
        let long = try await answer(["--version"])
        let word = try await answer(["version"])

        XCTAssertEqual(long.output, word.output)
        XCTAssertTrue(long.output.hasSuffix("\n"))
        XCTAssertEqual(long.code, 0)
        XCTAssertFalse(CommandLineCall(arguments: ["version"])?.rule.flags.contains(.needsApp) ?? true)
    }

    func testTheFlagsAboutTheCommandTakeNoOtherWords() {
        XCTAssertEqual(CommandLineCall(arguments: ["--version", "foo"])?.value as? CallFault, .unknown(["--version", "foo"]))
        XCTAssertEqual(CommandLineCall(arguments: ["help", "--help"])?.value as? HelpCall, .list)
        XCTAssertEqual(CommandLineCall(arguments: ["--help", "spot"])?.value as? HelpCall, .verbs("spot", verb: []))
    }

    func testAnUnknownLongFlagIsAFaultAndNeverStartsTheAppWindow() {
        XCTAssertEqual(CommandLineCall(arguments: ["--frobnicate"])?.value as? CallFault, .unknown(["--frobnicate"]))
        XCTAssertNil(CommandLineCall(arguments: ["-NSDocumentRevisionsDebugMode", "YES"]))
    }

    func testHelpAsJSONListsEachVerbWithItsEffect() async throws {
        let answer = try await answer(["help", "--json"])
        let entries = try JSONSerialization.jsonObject(with: Data(answer.output.utf8)) as? [[String: Any]] ?? []
        let copy = entries.first { $0["command"] as? String == "openspot clipboard copy" }
        let show = entries.first { $0["command"] as? String == "openspot spot open" }

        XCTAssertEqual(copy?["form"] as? String, "[file]... [--text <words>] [--secret]")
        XCTAssertEqual(copy?["effect"] as? String, "changes")
        XCTAssertEqual(show?["needsApp"] as? Bool, true)
        XCTAssertFalse(entries.contains { ($0["command"] as? String)?.hasPrefix("openspot helper") == true })
        XCTAssertEqual(answer.code, 0)
    }

    func testTheGuidePrintsOneTopicOrTheListOfTopics() async throws {
        let map = try await answer(["guide"])
        let topic = try await answer(["guide", "show-a-list"])
        let missing = try await answer(["guide", "show-list"])

        XCTAssertTrue(map.output.contains("\n## Start\n\nshow-a-list "), map.output)
        XCTAssertTrue(map.output.contains("\n## More\n\nadd-buttons "), map.output)
        XCTAssertEqual(topic.output, "# Show a list\n\nPrint rows.\n\n```sh\n# title=List\n## not a topic\n```\n\n## Rows\n\nOne per item.\n")
        XCTAssertEqual(missing.errors, "The guide has no part show-list. Did you mean `openspot guide show-a-list`? Run `openspot guide` for the map, or `openspot guide --find show-list`.\n")
        XCTAssertEqual(missing.code, 2)
    }

    func testAWordOfAPageTitlePrintsThatPageAndAWordOfTheTextListsWhereItIs() async throws {
        let titled = try await answer(["guide", "buttons"])
        let once = try await answer(["guide", "item"])
        let many = try await answer(["guide", "print"])

        XCTAssertEqual(titled.output, "# Add buttons\n\nPrint buttons.\n")
        XCTAssertEqual(once.output, "show-a-list/rows    One per item.\n")
        XCTAssertEqual(many.output, "show-a-list    Print rows.\nadd-buttons    Print buttons.\n")
        XCTAssertEqual(many.code, 0)
    }
}
