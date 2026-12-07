import XCTest
@testable import OpenspotCore

@MainActor
final class FailureEntryTests: PanelCase {
    private var clock = FakeClock()

    override func setUp() async throws {
        try await super.setUp()
        let files = model.files
        model.quit()
        let runs = SpotRuns(clock: clock.value, stopPause: stopPause, log: CallLog(folder: folder.appendingPathComponent("logs")), timeline: folder.appendingPathComponent("config/timeline", isDirectory: true))
        model = SpotsModel(host: host, files: files, runs: runs)
        host.model = model
        takeCalls()
        try script("reader", toml: "title = 'Reader'\nuses = { timeline = '', spots = '' }", "printf 'item=r\\ntitle=R\\n'")
    }

    private func listed(_ words: [String]) async throws -> [TextBlock] {
        let api = try XCTUnwrap(model.runs.api)
        let caller = SpotCaller(spot: try XCTUnwrap(model.runsByID["reader"]?.spot))
        let work = try XCTUnwrap(api.work(for: CommandRequest(arguments: ["timeline", "list", "--all"] + words, folder: folder.path, caller: caller), input: { "" }))
        let answer = await work()
        XCTAssertEqual(answer.code, 0, answer.errors)
        return TextBlock.blocks(in: answer.output)
    }

    private func failures() -> [TimelineEntry] {
        let query = try? TimelineSearch(text: "tag:failure").query(from: Timeline.Query(), at: clock.time)
        return query.flatMap { model.runs.timeline.list($0, at: clock.time) } ?? []
    }

    private func show(_ id: String) async throws {
        model.isShown = true
        model.panelWillShow()
        model.press(id)
        let entry = try XCTUnwrap(model.entry(id))
        try await wait("the failure of \(id)") { self.model.failure(of: entry) != nil }
    }

    func testAShowThatExitsWithACodeKeepsAHiddenFailureWithItsLog() async throws {
        try script("broken", toml: "title = 'Broken'", "echo 'jq: command not found' >&2\nexit 127")
        await model.reload()

        try await show("broken")
        try await wait("the failure entry") { self.failures().count == 1 }

        let found = try await listed(["--search", "tag:failure"])
        XCTAssertEqual(found.first?.value("spot"), "broken")
        XCTAssertEqual(found.first?.value("title"), "Broken failed")
        XCTAssertEqual(found.first?.value("detail"), "jq: command not found")
        XCTAssertEqual(found.first?.values("tag"), ["failure"])
        XCTAssertTrue(found.first?.value("text")?.contains("exit 127") == true, found.first?.value("text") ?? "")
        XCTAssertTrue(found.first?.value("text")?.contains("stderr:\njq: command not found") == true)
        XCTAssertEqual(PeekAct.actions(of: Array(found.dropFirst())).map(\.title), ["Copy prompt for AI", "Edit"])
        XCTAssertEqual(found.dropFirst().flatMap { $0.values("action") }, ["spot prompt broken", "spot edit broken"])
        let plain = try await listed([])
        let about = try await listed(["--about", "broken"])
        clock.advance(by: 7200)
        let folded = try await listed(["--fold", "1h"])
        XCTAssertFalse(plain.contains { $0.value("spot") == "broken" })
        XCTAssertFalse(folded.contains { $0.value("spot") == "broken" || $0.value("count") != nil })
        XCTAssertEqual(about.filter { $0.value("item") != nil }.map { $0.value("title") }, ["Broken failed"])
    }

    func testAShowThatPrintsNothingButStderrFails() async throws {
        try script("quiet", toml: "title = 'Quiet'", "echo 'no token in config' >&2")
        await model.reload()

        try await show("quiet")

        XCTAssertEqual(model.failure(of: try XCTUnwrap(model.entry("quiet"))), "no token in config")
        try await wait("the failure entry") { self.failures().first?.detail == "no token in config" }
    }

    func testTheEntrySaysWhatTheCardSays() async throws {
        try script("mute", toml: "title = 'Mute'", "exit 3")
        await model.reload()

        try await show("mute")
        try await wait("the failure entry") { self.failures().count == 1 }

        XCTAssertEqual(failures().first?.detail, model.failure(of: try XCTUnwrap(model.entry("mute"))))
    }

    func testTheToastOfAFailureOpensTheFailuresOfItsSpot() async throws {
        try script("broken", toml: "title = 'Broken'", "echo 'boom' >&2\nexit 1")
        await model.reload()

        try await show("broken")
        let note = try XCTUnwrap(host.toasts.last { $0.spot == "broken" || $0.note.kind == .failure }?.note)

        XCTAssertEqual(note.fix, .failures("broken"))
        XCTAssertEqual(note.fix?.title, "Show in Timeline")
    }

    func testTheSameFailureAgainKeepsOneEntry() async throws {
        try script("broken", toml: "title = 'Broken'", "echo 'boom' >&2\nexit 1")
        await model.reload()
        try await show("broken")
        try await wait("the failure entry") { self.failures().count == 1 }

        let log = CallLog(folder: folder.appendingPathComponent("logs"))
        model.runsByID["broken"]?.show(need: .change)
        try await wait("the second run") { log.text(of: "broken").components(separatedBy: CallLog.recordMark).count == 3 }

        XCTAssertEqual(failures().count, 1)
    }

    func testAPausedTimelineKeepsNoFailure() async throws {
        model.runs.timeline.pause(until: clock.time.addingTimeInterval(3600), at: clock.time)
        try script("broken", toml: "title = 'Broken'", "echo 'boom' >&2\nexit 1")
        await model.reload()

        try await show("broken")
        model.runs.timeline.pause(until: nil, at: clock.time)
        try script("later", toml: "title = 'Later'", "echo 'later' >&2\nexit 1")
        await model.reload()
        try await show("later")
        try await wait("the later failure") { self.failures().count == 1 }

        XCTAssertEqual(failures().map(\.spot), ["later"])
    }
}
