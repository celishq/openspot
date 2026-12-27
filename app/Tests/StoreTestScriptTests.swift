import XCTest

final class StoreTestScriptTests: XCTestCase {
    private func test(_ id: String, command: String?) throws -> (code: Int32, output: String, errors: String) {
        let root = try temporaryFolder()
        let scripts = root.appendingPathComponent("scripts", isDirectory: true)
        try FileManager.default.createDirectory(at: scripts, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: root.appendingPathComponent("app/Tests/Spots/store/clock"), withIntermediateDirectories: true)
        try "".write(to: root.appendingPathComponent("app/Tests/Spots/store/clock/ClockSpotTests.swift"), atomically: true, encoding: .utf8)
        try "#!/bin/sh\n".writeScript(to: root.appendingPathComponent("store/clock.spot/clock.sh"), toml: "title = \"Clock\"\n" + (command.map { "test = \"\($0)\"\n" } ?? ""))
        for script in ["store-test.sh", "store-test-classes.sh", "store-ids.sh", "spot-tests.sh", "spot-toml.sh", "checks.sh"] {
            try FileManager.default.copyItem(at: Repo.root.appendingPathComponent("scripts/\(script)"), to: scripts.appendingPathComponent(script))
        }
        try FileManager.default.copyItem(at: Repo.root.appendingPathComponent("Makefile"), to: root.appendingPathComponent("Makefile"))

        let ran = try URL(fileURLWithPath: "/usr/bin/make").run(["store-test", "S=\(id)", "GENERATE=true", "XCODE=echo app tests"], environment: ["PATH": "/usr/bin:/bin"], in: root)
        return (ran.code, ran.output, ran.errors)
    }

    func testAFailedTestOfTheSpotItselfFailsTheRunBeforeTheAppTests() throws {
        let ran = try test("clock", command: "echo wrong time; exit 1")

        XCTAssertNotEqual(ran.code, 0)
        XCTAssertTrue(ran.output.contains("The tests of store/clock.spot failed:\nwrong time"), ran.output)
        XCTAssertFalse(ran.output.contains("\napp tests"), ran.output)
    }

    func testASpotThatPassesItsOwnTestsRunsItsAppTests() throws {
        let ran = try test("clock", command: "touch ran")

        XCTAssertEqual(ran.code, 0, ran.output)
        XCTAssertTrue(ran.output.contains("Spot tests passed.\n"), ran.output)
        XCTAssertTrue(ran.output.contains("-only-testing:OpenspotTests/ClockSpotTests test\n"), ran.output)
    }

    func testASpotWithNoTestsOfItsOwnRunsItsAppTests() throws {
        let ran = try test("clock", command: nil)

        XCTAssertEqual(ran.code, 0, ran.output)
        XCTAssertTrue(ran.output.contains("-only-testing:OpenspotTests/ClockSpotTests test\n"), ran.output)
    }

    func testAnUnknownSpotFailsTheRun() throws {
        let ran = try test("nope", command: nil)

        XCTAssertNotEqual(ran.code, 0)
        XCTAssertTrue(ran.errors.contains("The store has no spot nope."), ran.errors)
        XCTAssertFalse(ran.output.contains("app tests"), ran.output)
    }
}
