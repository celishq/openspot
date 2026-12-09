import XCTest
@testable import OpenspotCore

@MainActor
final class SpotRunStateTests: XCTestCase {
    private var clock: FakeClock!
    private var runs: SpotRuns!
    private var held: HeldSpot!
    private var records: [CallLog.Record] = []

    override func setUp() async throws {
        clock = FakeClock()
        runs = SpotRuns(clock: clock.value, stopPause: 0.2)
        held = try HeldSpot(program: try temporaryFolder().appendingPathComponent("script.spot/script.sh")) { [unowned self] in runs }
        runs.onCall = { [unowned self] record in records.append(record) }
    }

    override func tearDown() async throws {
        held.endAll()
        runs.quit()
        try await wait("the end of each held process") { self.held.live.isEmpty }
    }

    private func spot(kind: SpotKind = .list, triggers: Manifest.Triggers = .sheet, commands: [Manifest.Action] = []) -> Spot {
        Spot(id: "script", name: "Script", url: held.program, kind: kind, triggers: triggers, commands: commands)
    }

    private func sheet(kind: SpotKind = .list, triggers: Manifest.Triggers = .sheet, commands: [Manifest.Action] = []) -> SpotRun {
        runs.run(for: spot(kind: kind, triggers: triggers, commands: commands))
    }

    private func sleeps(_ count: Int = 1) async throws {
        try await wait("\(count) sleeps on the clock") { self.clock.sleepCount == count }
    }

    private func answer(_ index: Int, with frame: String? = nil, of sheet: SpotRun) async throws {
        let call = try await held.call(index)
        if let frame { held.frame(frame, of: call) }
        held.end(call)
        try await wait("the end of call \(index)") { !sheet.calls.contains { $0 === call } }
    }

    private func opened(searches: Bool = false, frame: String = "item=a\ntitle=A\n") async throws -> SpotRun {
        let sheet = sheet(triggers: Manifest.Triggers(events: [searches ? EventName.sheetText : EventName.sheetOpen]))
        sheet.open {}
        try await answer(0, with: frame, of: sheet)
        try await wait("the first answer") { sheet.answered != nil }
        return sheet
    }

    func testClosingStopsAReadThatNothingElseWants() async throws {
        let sheet = sheet()

        sheet.open {}
        sheet.close()

        XCTAssertTrue(sheet.calls.isEmpty)
        try await wait("the end of the read") { !sheet.isShowing && !sheet.list.isLoading }
        XCTAssertEqual(sheet.list.shown.count, 0)
    }

    func testATypedTextReachesTheScriptAfterItsPause() async throws {
        let sheet = try await opened(searches: true)

        sheet.search("rep")
        try await sleeps()
        clock.advance(by: 0.2)
        XCTAssertTrue(sheet.calls.isEmpty)
        clock.advance(by: 0.1)

        let search = try await held.call(1)
        XCTAssertEqual(search.message.text, "input.openspot.value=rep\n")
    }

    func testAStoppedSearchChangesNothing() async throws {
        let sheet = try await opened(searches: true)
        sheet.search("slow")
        try await sleeps()
        clock.advance(by: 0.3)
        let search = try await held.call(1)

        sheet.close()
        held.frame("item=b\ntitle=B\n\nitem=c\ntitle=C\n", of: search)
        try await wait("the end of the search") { sheet.calls.isEmpty && !sheet.isShowing }

        XCTAssertTrue(search.isStopped)
        XCTAssertEqual(sheet.list.shown.map(\.run), ["a"])
    }

    func testAnOlderAnswerDoesNotReplaceANewerChange() async throws {
        let sheet = try await opened(frame: "frame=\nclass=gap-inner\n\nfield=a\ntitle=start\nvalue=x\n")
        let part = try XCTUnwrap(sheet.panel?.parts.first)
        sheet.set(part, to: "old")
        try await sleeps()
        clock.advance(by: 0.3)
        let older = try await held.call(1)

        sheet.set(part, to: "new")
        try await sleeps(2)
        clock.advance(by: 0.3)
        let newer = try await held.call(2)
        held.frame("frame=\nclass=gap-inner\n\nfield=a\ntitle=new\nvalue=x\n", of: newer)
        held.end(newer)
        try await wait("the newer answer") { sheet.panel?.parts.first?.title == "new" }
        held.frame("frame=\nclass=gap-inner\n\nfield=a\ntitle=old\nvalue=x\n", of: older)
        held.end(older)
        try await wait("the end of the older process") { !sheet.processes.contains { $0.first === older } }

        XCTAssertEqual([older, newer].map { call in call.message.inputs.last { $0.key == "openspot.value" }?.value }, ["old", "new"])
        XCTAssertEqual(sheet.panel?.parts.first?.title, "new")
        XCTAssertEqual(sheet.panel?.parts.first?.value, "new")
    }

    func testAReadAskedDuringAReadRunsAfterIt() async throws {
        let sheet = sheet()
        sheet.show(need: .change)
        sheet.show(need: .change)
        XCTAssertEqual(sheet.calls.count, 1)

        try await answer(0, with: "text=a\nvalue=A\n", of: sheet)

        _ = try await held.call(1)
        XCTAssertTrue(sheet.isShowing)
    }

    func testAReadThatPrintsNothingAnswersWithNoRows() async throws {
        let sheet = try await opened()

        sheet.show(need: .change)
        try await answer(1, of: sheet)

        try await wait("the empty answer") { sheet.list.shown.isEmpty && !sheet.isShowing }
        XCTAssertTrue(sheet.calls.isEmpty)
    }

    func testAToggleThatFailsIsUndone() async throws {
        let sheet = sheet(kind: .toggle, triggers: Manifest.Triggers())
        var failures: [String] = []
        sheet.onReport = { if case .toast(let note) = $0, note.kind == .failure, note.fix == nil || note.fix == .failures(sheet.spot.id) { failures.append(note.words) } }

        sheet.pressCard()
        XCTAssertEqual(sheet.state.on, true)
        held.end(try await held.call(0), code: 1, errors: "No power")

        try await wait("the failure") { failures == ["No power"] }
        XCTAssertNotEqual(sheet.state.on, true)
        XCTAssertFalse(sheet.isCardRunning)
    }

    func testAReadFollowsWorkThatDrewNoPicture() async throws {
        let sheet = try await opened()

        sheet.pick(SpotItem(title: "A", run: "a"))
        try await answer(1, with: "toast=Done\n", of: sheet)

        _ = try await held.call(2)
        XCTAssertEqual(held.arguments(), [["show"], ["press", "a"], ["show"]])
    }

    func testNoReadFollowsWorkThatDrewAPicture() async throws {
        let sheet = try await opened()

        sheet.pick(SpotItem(title: "A", run: "a"))
        try await answer(1, with: "item=b\ntitle=B\n", of: sheet)

        try await wait("the picture") { sheet.list.shown.map(\.run) == ["b"] }
        XCTAssertTrue(sheet.calls.isEmpty)
        XCTAssertEqual(held.arguments(), [["show"], ["press", "a"]])
    }

    func testWorkShowsOnceTheClockHasRunOneSecond() async throws {
        let sheet = sheet(kind: .launch, triggers: Manifest.Triggers())

        sheet.pressCard()
        try await sleeps()
        clock.advance(by: 0.9)
        XCTAssertTrue(sheet.acts.isEmpty)
        clock.advance(by: 0.1)

        try await wait("the shown work") { !sheet.acts.isEmpty }
        let press = try await held.call(0)
        XCTAssertEqual(sheet.acts.map(\.id), [press.id])
    }

    private func inMenuBar(triggers: Manifest.Triggers = Manifest.Triggers()) -> SpotRun {
        var spot = spot(triggers: triggers)
        spot.places = [.panel, .menuBar]
        runs.take(ScanResult(files: [SpotFile(id: "script", spots: [spot])], refused: []), menuBar: ["script"])
        return runs.byID["script"]!
    }

    private func readInMenuBar() async throws -> (SpotRun, Int) {
        let sheet = inMenuBar(triggers: Manifest.Triggers(events: [EventName.panelOpen, EventName.sheetOpen, "openspot.clipboard.change"]))
        let first = sheet.calls.count
        for index in 0..<first { try await answer(index, of: sheet) }
        sheet.show(need: .change, event: .panel)
        return (sheet, first)
    }

    func testASheetOpenAndAnEventDuringOneReadEachReadWithTheirOwnReason() async throws {
        let (sheet, first) = try await readInMenuBar()

        sheet.open {}
        sheet.show(need: .clock, event: .event("openspot.clipboard.change", value: nil))
        try await answer(first, of: sheet)
        _ = try await held.call(first + 1)
        XCTAssertEqual(held.sent.dropFirst(first).map(\.event?.name), ["openspot.panel.open", "openspot.sheet.open"])
        try await answer(first + 1, of: sheet)
        _ = try await held.call(first + 2)

        XCTAssertEqual(held.sent.dropFirst(first).map(\.event?.name), ["openspot.panel.open", "openspot.sheet.open", "openspot.clipboard.change"])
    }

    func testASheetThatClosesDuringAReadGetsNoReadForItsOpen() async throws {
        let (sheet, first) = try await readInMenuBar()

        sheet.open {}
        sheet.close()
        let read = try await held.call(first)
        try await answer(first, of: sheet)

        XCTAssertFalse(read.isStopped)
        XCTAssertTrue(sheet.calls.isEmpty)
        XCTAssertEqual(held.sent.dropFirst(first).map(\.event?.name), ["openspot.panel.open"])
    }

    func testWorkShorterThanItsPauseTellsNoReaderOfTheWorkOrTheMenuBar() async throws {
        let sheet = inMenuBar()
        nonisolated(unsafe) var told: [String] = []
        withObservationTracking { _ = sheet.acts } onChange: { told.append("work") }
        withObservationTracking { _ = sheet.shownState } onChange: { told.append("state") }
        withObservationTracking { _ = self.runs.menuBarMarks } onChange: { told.append("marks") }
        withObservationTracking { _ = self.runs.runningSummary } onChange: { told.append("summary") }

        sheet.pressCard()
        try await answer(0, of: sheet)

        XCTAssertEqual(told, [])
    }

    func testAFrameOfACallTellsOnlyTheReaderOfItsStatus() async throws {
        let sheet = sheet(kind: .launch, triggers: Manifest.Triggers())
        sheet.pressCard()
        let call = try await held.call(0)
        nonisolated(unsafe) var told: Set<String> = []
        let reads: [String: () -> Void] = [
            "status": { _ = call.status },
            "stopped": { _ = call.isStopped },
            "processes": { _ = sheet.processes },
            "calls": { _ = sheet.calls },
            "acts": { _ = sheet.acts },
            "state": { _ = sheet.shownState },
            "summary": { _ = self.runs.runningSummary },
        ]
        for (name, read) in reads { withObservationTracking(read) { told.insert(name) } }

        held.frame("frame=\ntitle=Copying\ndetail=1 of 3\n", of: call)

        try await wait("the status") { call.status?.detail == "1 of 3" }
        XCTAssertEqual(told, ["status"])
    }

    func testWorkPastItsPauseShowsInTheRunningSummaryUntilItEnds() async throws {
        let sheet = inMenuBar()
        sheet.pressCard()
        try await sleeps()
        nonisolated(unsafe) var told = 0
        withObservationTracking { _ = self.runs.runningSummary } onChange: { told += 1 }

        clock.advance(by: 1)
        try await wait("the summary") { self.runs.runningSummary == "Script is running" }
        XCTAssertEqual(told, 1)
        XCTAssertEqual(runs.actSpot, "script")
        try await answer(0, of: sheet)

        XCTAssertNil(runs.runningSummary)
        XCTAssertTrue(sheet.acts.isEmpty)
    }

    func testANewReadingTellsTheReaderOfTheMarksAndTheSameReadingDoesNot() async throws {
        let sheet = inMenuBar(triggers: Manifest.Triggers(every: 60))
        try await answer(0, with: "frame=\nclass=gap-inner\n\nnumber=n\nclass=menubar:flex\nvalue=3\n", of: sheet)
        try await wait("the first reading") { !self.runs.menuBarMarks.isEmpty && !sheet.isShowing }
        nonisolated(unsafe) var told = 0
        withObservationTracking { _ = self.runs.menuBarMarks } onChange: { told += 1 }

        sheet.show(need: .change)
        try await answer(1, with: "frame=\nclass=gap-inner\n\nnumber=n\nclass=menubar:flex\nvalue=3\n", of: sheet)
        try await wait("the same reading") { !sheet.isShowing }
        XCTAssertEqual(told, 0)
        sheet.show(need: .change)
        try await answer(2, with: "frame=\nclass=gap-inner\n\nnumber=n\nclass=menubar:flex\nvalue=4\n", of: sheet)

        try await wait("the new reading") { told == 1 }
        XCTAssertEqual(runs.menuBarMarks.map(\.id), ["script"])
    }

    func testAnOpenPanelWithNothingDueSetsNoWake() async throws {
        let sheet = inMenuBar()

        runs.raise(.panel)
        sheet.pressCard()

        try await wait("the pause of the work") { self.clock.sleepCount >= 1 }
        XCTAssertFalse(runs.clockWatch.isWaiting)
        XCTAssertEqual(clock.sleepCount, 1)
    }

    func testAPanelOpenLooksAtTheClockOnce() async throws {
        runs.quit()
        let fake = clock.value
        nonisolated(unsafe) var looks = 0
        runs = SpotRuns(clock: RunClock(now: {
            looks += 1
            return fake.now()
        }, sleep: fake.sleep), stopPause: 0.2)
        let sheet = inMenuBar(triggers: Manifest.Triggers(every: 60))
        try await answer(0, of: sheet)
        try await wait("the end of the read") { !sheet.isShowing }
        let before = looks

        runs.raise(.panel)

        XCTAssertEqual(looks - before, 1)
    }

    func testTheClockSleepsUntilTheNextReadIsDue() async throws {
        let sheet = inMenuBar(triggers: Manifest.Triggers(every: 60))
        try await answer(0, of: sheet)
        try await wait("the schedule") { self.clock.isSleeping(for: 60) }

        clock.advance(by: 59)
        runs.raise(.panel)
        XCTAssertTrue(sheet.calls.isEmpty)
        try await wait("the schedule kept") { self.clock.isSleeping(for: 1) && self.clock.sleepCount == 1 }
        clock.advance(by: 1)

        _ = try await held.call(1)
    }

    func testASpotThatComesBackReadsAtOnce() async throws {
        var spot = spot(triggers: Manifest.Triggers(every: 60))
        spot.places = [.panel, .menuBar]
        let scan = ScanResult(files: [SpotFile(id: "script", spots: [spot])], refused: [])
        runs.take(scan, menuBar: ["script"])
        try await answer(0, of: try XCTUnwrap(runs.byID["script"]))
        clock.advance(by: 10)

        runs.take(ScanResult(files: [], refused: []), menuBar: ["script"])
        runs.take(scan, menuBar: ["script"])

        XCTAssertEqual(runs.byID["script"]?.calls.count, 1)
    }

    func testQuickPressesOfAKeyWaitUpToTheirLimit() async throws {
        let sheet = sheet(kind: .launch, triggers: Manifest.Triggers(), commands: Manifest(text: TestSpot.command, folder: "").actions.filter { $0.title != nil })

        for _ in 0..<10 { sheet.pressKey("go") }
        for index in 0...SpotRun.waitingLimit { try await answer(index, of: sheet) }

        try await wait("the end of the presses") { sheet.calls.isEmpty }
        XCTAssertEqual(held.sent.count, 1 + SpotRun.waitingLimit)
    }

    func testWorkThatWakesBeforeItsTimeSleepsForTheTimeLeft() async throws {
        runs.quit()
        let fake = clock.value
        nonisolated(unsafe) var early = true
        runs = SpotRuns(clock: RunClock(now: fake.now, sleep: { duration, tolerance in
            if early {
                early = false
                return
            }
            try await fake.sleep(duration, tolerance)
        }), stopPause: 0.2)
        let sheet = sheet(kind: .launch, triggers: Manifest.Triggers())

        sheet.pressCard()
        try await sleeps()
        clock.advance(by: 1)

        try await wait("the shown work") { !sheet.acts.isEmpty }
    }

    func testAFormCallAnswersWithItsFrameOfFieldsAndTheRowItNames() async throws {
        let sheet = try await opened()
        let action = CommandAction(id: "new", title: "New")
        async let answer = sheet.form(action, item: nil)
        let call = try await held.call(1)

        held.frame("form=\ntitle=New\n\nfield=a\ntitle=A\n", of: call)
        held.frame("toast=Ready\n", of: call)
        held.end(call)

        let form = try await answer
        XCTAssertEqual(form?.fields.map(\.name), ["a"])
        try await wait("the end of the call") { sheet.calls.isEmpty }
    }

    func testAStoppedFormCallAnswersNothing() async throws {
        let sheet = try await opened()
        let action = CommandAction(id: "new", title: "New")
        async let answer = sheet.form(action, item: nil)
        let call = try await held.call(1)

        sheet.cancel(call)
        held.end(call)

        let form = try await answer
        XCTAssertNil(form)
    }

    func testEachCallIsCountedAndReachesTheLogWithItsFramesAndItsEnd() async throws {
        let sheet = try await opened()

        sheet.pick(SpotItem(title: "A", run: "a"))
        let press = try await held.call(1)
        held.frame("toast=Done\n", of: press)
        held.end(press, code: 2, errors: "No")

        try await wait("the record of the press") { self.records.count == 2 }
        XCTAssertEqual(records.map(\.arguments), [["show"], ["press"]])
        XCTAssertTrue(records[1].input?.contains("input.openspot.item=a\n") == true, records[1].input ?? "")
        XCTAssertEqual(records[1].frames, ["toast=Done\n"])
        XCTAssertEqual(records[1].ending, "exit 2")
        XCTAssertEqual(runs.usage.counts["script"]?.runs, 2)
        XCTAssertEqual(runs.usage.counts["script"]?.failures.count, 1)
        _ = sheet
    }
}
