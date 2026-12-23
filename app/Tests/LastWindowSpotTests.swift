import XCTest
@testable import OpenspotCore

@MainActor
final class LastWindowSpotTests: XCTestCase {
    private var folder: URL!
    private var runs: SpotRuns!

    override func setUp() async throws {
        folder = try temporaryFolder()
        let f = folder.path
        try fake("openspot", """
            case "$1 $2" in
              'apps list') [ -f '\(f)/unlisted' ] && exit 1; printf 'item=%s\\ntitle=Musik\\npid=7\\npath=/System/Applications/Music.app\\n\\n' "$3" ;;
              'window list') echo "list $3" >> '\(f)/calls'; [ -f '\(f)/locked' ] && exit 1; cat '\(f)/windows' 2>/dev/null ;;
              *) printf '%s\\n' "$*" >> '\(f)/calls' ;;
            esac
            exit 0
            """)
        try fake("sleep", "echo \"sleep $1\" >> '\(f)/calls'")
        runs = SpotRuns(
            environment: ["PATH": "\(folder.appendingPathComponent("tools").path):/usr/bin:/bin", "HOME": f + "/home", "TMPDIR": f + "/", "OPENSPOT_SH": try XCTUnwrap(TestEnvironment.values["OPENSPOT_SH"])],
            stopPause: 0.2
        )
    }

    override func tearDown() async throws {
        runs.quit()
    }

    private func fake(_ name: String, _ body: String) throws {
        try "#!/bin/sh\n\(body)\n".writeScript(to: folder.appendingPathComponent("tools").appendingPathComponent(name))
    }

    private func calls() -> [String] {
        ((try? String(contentsOf: folder.appendingPathComponent("calls"), encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)
    }

    private func close(_ app: String, keeping keep: String = "") async throws -> [String] {
        let spot = try XCTUnwrap(try Repo.scan("last-window"))
        if !keep.isEmpty { runs.take(settings: [KeptSetting(spot: spot.id, key: "keep", value: keep)]) }
        let ended = expectation(description: "the run of the close")
        runs.run(for: spot).trigger(ScriptEntry.event(EventName.windowClose).message([app]), key: EventName.windowClose) { _ in ended.fulfill() }
        await fulfillment(of: [ended], timeout: 60)
        return calls()
    }

    func testAnAppWithNoWindowLeftQuitsAfterAPause() async throws {
        let calls = try await close("com.apple.Music")

        XCTAssertEqual(calls, ["sleep 2", "list com.apple.Music", "apps quit com.apple.Music"])
    }

    func testAnAppWithAWindowLeftStaysOpen() async throws {
        try "item=7\nstate=elsewhere\n".write(to: folder.appendingPathComponent("windows"), atomically: true, encoding: .utf8)

        let calls = try await close("com.apple.Music")

        XCTAssertEqual(calls, ["sleep 2", "list com.apple.Music"])
    }

    func testAnAppWhoseWindowsCannotBeReadStaysOpen() async throws {
        try "".write(to: folder.appendingPathComponent("locked"), atomically: true, encoding: .utf8)

        let calls = try await close("com.apple.Music")

        XCTAssertEqual(calls, ["sleep 2", "list com.apple.Music"])
    }

    func testAnAppThatOpenspotCannotNameStaysOpen() async throws {
        try "".write(to: folder.appendingPathComponent("unlisted"), atomically: true, encoding: .utf8)

        let calls = try await close("com.apple.Music", keeping: "Musik")

        XCTAssertEqual(calls, [])
    }

    func testFinderStaysOpen() async throws {
        let calls = try await close("com.apple.finder")

        XCTAssertEqual(calls, [])
    }

    func testAnAppOfTheListStaysOpenByItsNameItsFileOrItsBundleID() async throws {
        for keep in ["Mail\nmusic", "Musik", "com.apple.Music", "/System/Applications/Music.app"] {
            let calls = try await close("com.apple.Music", keeping: keep)

            XCTAssertEqual(calls, [], keep)
        }
    }

    func testAPartOfANameKeepsNothingOpen() async throws {
        let calls = try await close("com.apple.Music", keeping: "Mus")

        XCTAssertEqual(calls.last, "apps quit com.apple.Music")
    }

    func testAnInstallStartsTheListWithTheAppsThatWorkWithNoWindow() async throws {
        let spot = try XCTUnwrap(try Repo.scan("last-window"))
        let ended = expectation(description: "the run of the install")

        runs.run(for: spot).trigger(ScriptEntry.event(EventName.spotInstall).message([]), key: EventName.spotInstall) { _ in ended.fulfill() }

        await fulfillment(of: [ended], timeout: 60)
        XCTAssertEqual(calls(), ["setting set keep /System/Applications/Music.app", "/System/Applications/Mail.app", "/System/Applications/Messages.app"])
    }
}
