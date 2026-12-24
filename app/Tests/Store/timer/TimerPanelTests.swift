import XCTest
@testable import OpenspotCore

@MainActor
final class TimerPanelTests: PanelCase {
    private let clock = FakeClock()

    private var tools: URL {
        folder.appendingPathComponent("tools", isDirectory: true)
    }

    override func runs(files: AppPlaces) -> SpotRuns {
        let environment = runEnvironment.merging(["PATH": "\(tools.path):/usr/bin:/bin"]) { _, new in new }
        return SpotRuns(environment: environment, clock: clock.value, stopPause: stopPause, timers: folder.appendingPathComponent("config/timers.json"), timeline: files.timeline)
    }

    override func launch() {
        super.launch()
        takeCalls()
    }

    override func setUp() async throws {
        try await super.setUp()
        try FileManager.default.createDirectory(at: core, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: Repo.spot("timer"), to: core.appendingPathComponent("timer.spot"))
        try BuiltClient.copy(to: tools.appendingPathComponent("openspot"))
        await model.reload()
    }

    private var kept: [SpotTimer] {
        model.runs.timers.of("timer")
    }

    private var marks: [String] {
        model.menuBarMarks.map { mark in if case .countdown(_, let title) = mark.mark.content { title } else { "other" } }
    }

    private func value(_ name: String) -> String? {
        kept.first?.inputs.first { $0.name == name }?.value
    }

    private func command(_ line: String) async throws {
        model.isShown = true
        model.panelWillShow()
        model.query = line
        model.selection = .card(0)
        model.runSelected()
    }

    private func openSheet() async throws {
        model.isShown = true
        model.panelWillShow()
        model.press("timer")
        try await wait("the sheet of Timer") { self.model.openSheetID == "timer" && self.titles.contains("5 minutes") }
    }

    private func press(_ title: String, _ handler: String? = nil) throws {
        let item = try XCTUnwrap(model.openItems?.shown.first { $0.title == title })
        model.runsByID["timer"]?.list.select(run: item.run)
        guard let handler else { return model.runSelectedItem() }
        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))
        model.pressMenu(row: try XCTUnwrap(model.menu?.shown.firstIndex { $0.title == handler }, "\(model.menu?.shown.map(\.title) ?? [])"))
    }

    func testTheSlashCommandStartsATimerThatShowsInTheMenuBarUntilItRings() async throws {
        XCTAssertEqual(marks, [])

        try await command("/timer 10m tea")

        try await wait("the timer in the menu bar") { self.marks == ["Tea"] }
        XCTAssertEqual(kept.count, 1)
        XCTAssertNil(model.openSheetID)
        let end = try XCTUnwrap(kept.first?.at)
        XCTAssertEqual(end.timeIntervalSinceNow, 600, accuracy: 30)

        clock.advance(by: end.timeIntervalSince(clock.time) + 1)

        try await wait("the end of the timer") { self.kept.isEmpty && self.marks.isEmpty }
        try await wait("its notification") { self.host.confirms.contains { $0.hasPrefix("Tea is done") } || self.model.toasts.queue.contains { "\($0)".contains("Tea is done") } }
    }

    func testABareSlashCommandOpensTheSheetAndStartsNothing() async throws {
        try await command("/timer")

        try await wait("the sheet") { self.model.openSheetID == "timer" && self.titles.contains("5 minutes") }
        XCTAssertEqual(kept, [])
    }

    func testAPressOfThePanelCardOpensTheSheetAndAPresetStartsATimer() async throws {
        try await openSheet()
        XCTAssertEqual(kept, [])

        try press("25 minutes")

        try await wait("the preset") { self.value("seconds") == "1500" && self.marks == [""] }
    }

    func testAPressPausesATimerWhichLeavesTheMenuBarAndASecondResumesIt() async throws {
        try await command("/timer 10m tea")
        try await wait("the timer") { self.marks == ["Tea"] }
        try await openSheet()
        try await wait("its row") { self.titles.contains("Tea") }

        try press("Tea")

        try await wait("the paused timer") { self.kept.count == 1 && self.kept.first?.at == nil && self.marks == [] }
        let left = try XCTUnwrap(value("left").flatMap(Double.init))
        XCTAssertEqual(left, 600, accuracy: 30)
        try await wait("the row of the paused timer") { self.model.openItems?.shown.first { $0.title == "Tea" }?.subtitle == "Paused" }

        try press("Tea")

        try await wait("the timer that runs again") { self.kept.first?.at != nil && self.marks == ["Tea"] }
    }

    func testAMenuRowAddsFiveMinutesAndCancelRemovesTheTimer() async throws {
        try await command("/timer 10m tea")
        try await wait("the timer") { self.marks == ["Tea"] }
        let end = try XCTUnwrap(kept.first?.at)
        try await openSheet()
        try await wait("its row") { self.titles.contains("Tea") }

        try press("Tea", "Add 5 Minutes")
        try await wait("the later end") { self.kept.count == 1 && (self.kept.first?.at).map { abs($0.timeIntervalSince(end) - 300) < 3 } == true }

        try press("Tea", "Cancel")
        try await wait("no timer") { self.kept.isEmpty && self.marks.isEmpty }
    }

    func testARunningTimerComesBackToTheMenuBarWhenTheSpotIsTurnedOnAgain() async throws {
        try await command("/timer 10m tea")
        try await wait("the timer") { self.marks == ["Tea"] }

        _ = try model.files.config.change { $0.set(setting: "enabled", of: "timer", to: "false") }
        await model.reload()
        XCTAssertEqual(marks, [])
        _ = try model.files.config.change { $0.set(setting: "enabled", of: "timer", to: "true") }
        await model.reload()

        try await wait("the timer in the menu bar again") { self.marks == ["Tea"] }
    }

    func testAClickOnTheMenuBarItemHangsTheSheetWithTheTimer() async throws {
        try await command("/timer 15s")
        try await wait("the timer") { self.marks == [""] }

        model.openFromMenuBar("timer")

        try await wait("the hung sheet") { self.host.hangs == ["timer"] && self.model.runs.floating.contains("timer") }
        try await wait("its rows") { self.model.runsByID["timer"]?.list.shown.contains { $0.title == "15 seconds" } == true }
    }

    func testTwoTimersRunAtOnceAndTheNextToEndLeads() async throws {
        try await command("/timer 20m laundry")
        try await wait("the first") { self.marks == ["Laundry"] }
        try await command("/timer 10m tea")

        try await wait("the one that ends first") { self.marks == ["Tea"] && self.kept.count == 2 }
    }
}
