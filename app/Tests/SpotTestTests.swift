import XCTest
@testable import OpenspotCore

@MainActor
final class SpotTestTests: XCTestCase {
    private var root: URL!
    private var places: AppPlaces!

    private var spots: URL { root.appendingPathComponent("spots", isDirectory: true) }
    private var cups: URL { spots.appendingPathComponent("cups.spot", isDirectory: true) }

    override func setUp() async throws {
        root = try temporaryFolder()
        places = .test(["OPENSPOT_CONFIG": root.appendingPathComponent("config").path, "OPENSPOT_SPOTS": spots.path])
    }

    private func write(test: String?) throws {
        let line = test.map { "test = \"\($0)\"\n" } ?? ""
        try "#!/bin/sh\necho 'title=Cups'\n".writeScript(to: cups.appendingPathComponent("cups.sh"), toml: "title = 'Cups'\n\(line)")
    }

    private func call(_ words: [String]) async throws -> CommandAnswer {
        let api = CommandAPI(mac: Mac(), places: places, app: FakeRunningApp())
        return await (try XCTUnwrap(api.work(for: CommandRequest(arguments: words, folder: root.path))))()
    }

    func testSpotTestRunsTheTestInTheSpotsFolderAndSaysItPasses() async throws {
        try write(test: "pwd > ran")

        let answer = try await call(["spot", "test", "cups"])

        XCTAssertEqual(answer.code, 0, answer.errors)
        XCTAssertEqual(answer.output, "Cups passes its tests.\n")
        let ran = try String(contentsOf: cups.appendingPathComponent("ran"), encoding: .utf8).trimmingCharacters(in: .newlines)
        XCTAssertEqual(URL(fileURLWithPath: ran).resolvingSymlinksInPath(), cups.resolvingSymlinksInPath())
    }

    func testSpotTestOfAFolderRunsItsTest() async throws {
        try write(test: "true")

        let answer = try await call(["spot", "test", cups.path])

        XCTAssertEqual(answer.code, 0, answer.errors)
        XCTAssertEqual(answer.output, "Cups passes its tests.\n")
    }

    func testATestThatFailsSaysItsLastLine() async throws {
        try write(test: "echo 'one is two' >&2; exit 3")

        let answer = try await call(["spot", "test", "cups"])

        XCTAssertEqual(answer.code, 1)
        XCTAssertEqual(answer.errors, "The tests of Cups failed: one is two\n")
    }

    func testASpotWithNoTestPasses() async throws {
        try write(test: nil)

        let answer = try await call(["spot", "test", "cups"])

        XCTAssertEqual(answer.code, 0, answer.errors)
        XCTAssertEqual(answer.output, "Cups has no tests. Name the command that runs them in test of its spot.toml.\n")
    }
}
