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
        try await wait("the sheet of Timer") { self.model.openSheetID == "timer" && self.model.runsByID["timer"]?.state.face.node("sheet-preset-0") != nil }
    }

    private func key(_ name: String) -> Bool {
        model.handlePanelKey(ActionKey(name: name, isCommand: true))
    }

    private func words(_ block: String) -> String? {
        let node = model.runsByID["timer"]?.state.face.node(block)
        return node?.value ?? node?.title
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

        try await wait("the sheet") { self.model.openSheetID == "timer" && self.model.runsByID["timer"]?.state.face.node("sheet-preset-0") != nil }
        XCTAssertEqual(kept, [])
    }

    func testAPressOfThePanelCardOpensTheSheetAndAKeyStartsItsPreset() async throws {
        try await openSheet()
        XCTAssertEqual(kept, [])

        XCTAssertTrue(key("3"))

        try await wait("the preset") { self.value("seconds") == "1500" && self.marks == [""] }
    }

    func testTheKeysOfTheSheetPauseResumeAndStopTheTimerThatLeads() async throws {
        try await command("/timer 10m tea")
        try await wait("the timer") { self.marks == ["Tea"] }
        try await openSheet()
        try await wait("the time in the sheet") { self.words("lead-words")?.hasPrefix("Tea · Ends") == true }

        XCTAssertTrue(key("1"))

        try await wait("the paused timer") { self.kept.count == 1 && self.kept.first?.at == nil && self.marks == [] }
        XCTAssertEqual(try XCTUnwrap(value("left").flatMap(Double.init)), 600, accuracy: 30)
        try await wait("its words") { self.words("lead-words") == "Tea · Paused" }

        XCTAssertTrue(key("1"))
        try await wait("the timer that runs again") { self.kept.first?.at != nil && self.marks == ["Tea"] }

        XCTAssertTrue(key("2"))
        try await wait("no timer") { self.kept.isEmpty && self.marks.isEmpty }
    }

    func testAMenuRowAddsFiveMinutes() async throws {
        try await command("/timer 10m tea")
        try await wait("the timer") { self.marks == ["Tea"] }
        let end = try XCTUnwrap(kept.first?.at)
        try await openSheet()
        try await wait("the time in the sheet") { self.words("lead-words")?.hasPrefix("Tea") == true }

        XCTAssertTrue(key("k"))
        model.pressMenu(row: try XCTUnwrap(model.menu?.shown.firstIndex { $0.title == "Add 5 Minutes" }, "\(model.menu?.shown.map(\.title) ?? [])"))

        try await wait("the later end") { self.kept.count == 1 && (self.kept.first?.at).map { abs($0.timeIntervalSince(end) - 300) < 3 } == true }
    }

    private func startTwo() async throws {
        try await command("/timer 10m tea")
        try await wait("the first") { self.marks == ["Tea"] }
        try await command("/timer 20m laundry")
        try await wait("both") { self.kept.count == 2 }
        try await openSheet()
        try await wait("the time in the sheet") { self.words("lead-words")?.hasPrefix("Tea") == true && self.titles.contains("Laundry") }
    }

    private func end(_ name: String) -> Date? {
        kept.first { $0.inputs.contains { $0.name == "name" && $0.value == name } }?.at
    }

    func testWithTwoTimersEachMenuRowAddsFiveMinutesToTheOneItNames() async throws {
        try await startTwo()
        let (tea, laundry) = (try XCTUnwrap(end("Tea")), try XCTUnwrap(end("Laundry")))

        XCTAssertTrue(key("k"))
        model.pressMenu(row: try XCTUnwrap(model.menu?.shown.firstIndex { $0.title == "Add 5 Minutes" }))
        try await wait("the later laundry") { self.end("Laundry").map { abs($0.timeIntervalSince(laundry) - 300) < 3 } == true }
        XCTAssertEqual(end("Tea"), tea)

        XCTAssertTrue(key("k"))
        model.pressMenu(row: try XCTUnwrap(model.menu?.shown.firstIndex { $0.title == "Add 5 Minutes to Tea" }, "\(model.menu?.shown.map(\.title) ?? [])"))
        try await wait("the later tea") { self.end("Tea").map { abs($0.timeIntervalSince(tea) - 300) < 3 } == true }
    }

    func testAPausedTimerKeepsTheLeadSoTheSameKeyResumesIt() async throws {
        try await startTwo()

        XCTAssertTrue(key("1"))
        try await wait("the paused lead") { self.words("lead-words") == "Tea · Paused" && self.marks == ["Laundry"] }

        XCTAssertTrue(key("1"))
        try await wait("both run") { self.marks == ["Tea"] && self.kept.allSatisfy { $0.at != nil } }
    }

    func testAHeldKeyStartsOneTimer() async throws {
        try await openSheet()

        XCTAssertTrue(key("1"))
        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "1", isCommand: true, isRepeat: true)))
        try await wait("the timer") { self.words("lead-words")?.hasPrefix("5 minutes") == true }
        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "3", isCommand: true, isRepeat: true)))

        XCTAssertTrue(key("1"))
        try await wait("the pause after it") { self.words("lead-words") == "5 minutes · Paused" }
        XCTAssertEqual(kept.count, 1)
    }

    func testTheKeysOfTheLargeCardStartAPresetThenStopIt() async throws {
        _ = try model.files.config.change {
            $0.arrangement.set(isOnPanel: true, of: "timer")
            $0.arrangement.set(size: .large, of: "timer")
        }
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        try await wait("the presets on the card") { self.words("card-preset-0-count") == "5" }
        model.selection = .card(try XCTUnwrap(model.visible.firstIndex { $0.id == "timer" }))

        XCTAssertTrue(key("1"))
        try await wait("the timer on the card") { self.value("seconds") == "300" && self.words("face-name") == "5 minutes" }
        XCTAssertNil(model.openSheetID)

        XCTAssertTrue(key("2"))
        try await wait("the empty card") { self.kept.isEmpty && self.words("card-preset-0-count") == "5" }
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
        try await wait("its time") { self.words("lead-words")?.hasPrefix("15 seconds") == true }
        XCTAssertEqual(windowBlocks.filter { ["search", "presets", "lead"].contains($0) }, ["lead"])

        XCTAssertTrue(model.handleFloatKey(ActionKey(name: "2", isCommand: true), in: "timer"))

        try await wait("no window once the timer is stopped") { self.kept.isEmpty && !self.model.runs.floating.contains("timer") }
    }

    func testAPauseInTheMenuBarWindowKeepsItOpenToResume() async throws {
        try await command("/timer 10m tea")
        try await wait("the timer") { self.marks == ["Tea"] }
        model.openFromMenuBar("timer")
        try await wait("its time") { self.model.runs.floating.contains("timer") && self.windowBlocks.contains("lead") }

        XCTAssertTrue(model.handleFloatKey(ActionKey(name: "1", isCommand: true), in: "timer"))

        try await wait("the paused timer") { self.words("lead-words") == "Tea · Paused" }
        XCTAssertTrue(model.runs.floating.contains("timer"))
    }

    private var windowBlocks: [String] {
        model.runsByID["timer"]?.panel.map { $0.tree.shown(in: $0.variants) } ?? []
    }

    func testTypedWordsShowTheTimerTheyAskForAndNoWordsShowThePresetsAgain() async throws {
        try await openSheet()
        try await wait("the presets") { self.windowBlocks.contains("presets") }
        XCTAssertEqual(model.runsByID["timer"]?.showsField, true)

        model.search("15s")
        try await wait("the row of the typed timer") { self.titles.first == "Start 15 seconds" }
        XCTAssertEqual(model.runsByID["timer"]?.showsField, true)
        XCTAssertFalse(windowBlocks.contains("presets"))
        XCTAssertEqual(model.runsByID["timer"]?.panel?.showsRows, true)

        model.search("")
        try await wait("the presets again") { self.windowBlocks.contains("presets") }
        model.search("15s")
        try await wait("the row again") { self.titles.first == "Start 15 seconds" && !self.windowBlocks.contains("presets") }
        model.runSelectedItem()

        try await wait("the timer") { self.value("seconds") == "15" }
    }

    func testTwoTimersRunAtOnceAndTheNextToEndLeads() async throws {
        try await command("/timer 20m laundry")
        try await wait("the first") { self.marks == ["Laundry"] }
        try await command("/timer 10m tea")

        try await wait("the one that ends first") { self.marks == ["Tea"] && self.kept.count == 2 }
    }
}
