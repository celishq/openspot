import XCTest
@testable import OpenspotCore

@MainActor
final class CallLogTests: SpotRunsCase {
    private var log: CallLog!

    override func setUp() async throws {
        try await super.setUp()
        log = CallLog(folder: folder.appendingPathComponent("logs"))
        runs = SpotRuns(clock: clock.value, stopPause: 0.2, log: log)
    }

    func testACallLeavesItsArgumentsItsInputItsFramesItsErrorsAndItsExit() async throws {
        try script(body: "cat > /dev/null; printf 'frame=\\ntitle=Half\\n---\\ntitle=Done\\n'; echo 'The server did not answer.' >&2; exit 3")
        let sheet = try sheet()

        sheet.run(CommandAction(id: "send", title: "Send"), item: SpotItem(title: "Home", run: "home"))
        try await wait("the record") { self.log.text(of: "script").contains("exit 3") }

        let text = log.text(of: "script")
        XCTAssertTrue(text.contains(" · send · "), text)
        XCTAssertTrue(text.contains("input.openspot.item=home"))
        XCTAssertTrue(text.contains("title=Half"))
        XCTAssertTrue(text.contains("title=Done"))
        XCTAssertTrue(text.contains("The server did not answer."))
    }

    func testTheLogOfOneSpotHoldsNoCallOfAnother() async throws {
        try script("one", "echo one")
        try script("two", "echo two")
        _ = try scanned()

        runs.byID["one"]?.pressCard()
        try await wait("the record of one") { self.log.text(of: "one").contains("exit 0") }

        XCTAssertEqual(log.text(of: "two"), "")
    }

    func testTheCallsOfASpotThatReachesTheAccountKeyStayOutOfTheLog() async throws {
        try script("vault", "echo secret-words")
        try script("plain", "echo plain")
        let found = try scanned()
        var vault = try XCTUnwrap(found.scripts.first { $0.id == "vault" })
        vault.uses = [.account]

        runs.run(for: vault.builtIn()).pressCard()
        try await wait("the call of the vault") { !self.log().isEmpty }
        try await allEnded()
        runs.byID["plain"]?.pressCard()
        try await wait("the record of the plain spot") { self.log.text(of: "plain").contains("exit 0") }

        XCTAssertEqual(log.text(of: "vault"), "")
    }

    func testATimedReadThatEndsWellLeavesNoRecordAndAPanelReadDoes() async throws {
        try script(toml: "[on]\n'openspot.panel.open' = true", "\(TestSpot.event)\necho \"title=$ev\"")
        let sheet = try sheet()

        sheet.show(event: .clock)
        try await wait("the end of the timed read") { self.log().count == 1 && sheet.calls.isEmpty }
        time += 10
        sheet.show(event: .panel)
        try await wait("the record of the panel read") { self.log.text(of: "script").contains("title=openspot.panel.open") }

        XCTAssertFalse(log.text(of: "script").contains("title=every"))
    }

    func testATimedReadThatFailsLeavesARecord() async throws {
        try script(toml: "[on]\n'openspot.panel.open' = true", "echo 'The sensor is gone.' >&2; exit 2")
        let sheet = try sheet()

        sheet.show(event: .clock)

        try await wait("the record") { self.log.text(of: "script").contains("The sensor is gone.") }
    }

    func testTheLogKeepsItsNewestCallsWithinItsLimitAndItsFileWithinTwiceIt() async throws {
        let small = CallLog(folder: folder.appendingPathComponent("small"), limit: 2_000)
        for number in 0..<40 {
            small.write(CallLog.Record(spot: "big", arguments: ["run", "\(number)"], input: nil, frames: [String(repeating: "x", count: 100)], errors: Data(), end: .ended, started: time, seconds: 0.1))
        }

        let text = small.text(of: "big")
        let file = try Data(contentsOf: folder.appendingPathComponent("small/big.log"))

        XCTAssertLessThanOrEqual(file.count, 4_000)
        XCTAssertLessThanOrEqual(text.utf8.count, 2_000)
        XCTAssertTrue(text.contains("run 39"))
        XCTAssertFalse(text.contains("run 0\n"))
        XCTAssertTrue(text.hasPrefix(CallLog.recordMark))
    }

    func testACallKeepsOnlyTheFramesThatItsRecordShows() {
        let small = CallLog(folder: folder.appendingPathComponent("small"), limit: 2_000)
        var frames: [String] = []
        for number in 0..<100 {
            small.add("frame \(number) " + String(repeating: "x", count: 90), to: &frames)
        }
        small.write(CallLog.Record(spot: "many", arguments: ["show"], input: nil, frames: frames, errors: Data(), end: .ended, started: time, seconds: 0.1))

        let text = small.text(of: "many")

        XCTAssertLessThan(frames.count, 10)
        XCTAssertTrue(text.contains("frame 99 "))
        XCTAssertFalse(text.contains("frame 90 "))
    }

    func testARecordMarksTheCutWhenItDropsAnOlderFrame() {
        let small = CallLog(folder: folder.appendingPathComponent("small"), limit: 2_000)

        small.write(CallLog.Record(spot: "cut", arguments: ["show"], input: nil, frames: [String(repeating: "a", count: 10), String(repeating: "b", count: 500)], errors: Data(), end: .ended, started: time, seconds: 0.1))

        XCTAssertTrue(small.text(of: "cut").contains("stdout:\n…" + String(repeating: "b", count: 500)))
    }

    func testAStreamThatIsNotTextShowsAsItsSize() async throws {
        try script(body: "cat > /dev/null; printf 'frame=\\ntitle=Done\\n'; printf '\\377\\376\\000\\001' >&2; exit 3")
        let sheet = try sheet()

        sheet.run(CommandAction(id: "send", title: "Send"), item: SpotItem(title: "Home", run: "home"))
        try await wait("the record") { self.log.text(of: "script").contains("exit 3") }

        let text = log.text(of: "script")
        XCTAssertTrue(text.contains("stderr:\nbinary, 4 bytes"), text)
        XCTAssertFalse(text.contains("\u{FFFD}"), text)
        XCTAssertTrue(text.contains("title=Done"), text)
    }

    func testAStreamOfTextThatHoldsTheReplacementCharacterShowsAsText() async throws {
        try script(body: "cat > /dev/null; printf 'frame=\\ntitle=Done\\n'; printf 'odd \\357\\277\\275 sign' >&2; exit 3")
        let sheet = try sheet()

        sheet.run(CommandAction(id: "send", title: "Send"), item: SpotItem(title: "Home", run: "home"))
        try await wait("the record") { self.log.text(of: "script").contains("exit 3") }

        XCTAssertTrue(log.text(of: "script").contains("stderr:\nodd \u{FFFD} sign"), log.text(of: "script"))
    }
}
