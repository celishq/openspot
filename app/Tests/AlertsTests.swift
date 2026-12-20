import XCTest
@testable import OpenspotCore

final class AlertsTests: PanelCase {
    private let clock = FakeClock()

    override var runClock: RunClock {
        clock.value
    }

    override var defaultConfig: URL? {
        Repo.root.appendingPathComponent("app/defaults.toml")
    }

    override func setUpFolder() throws {
        try FileManager.default.createDirectory(at: core, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: Repo.root.appendingPathComponent("core/alerts.spot"), to: core.appendingPathComponent("alerts.spot"))
    }

    private let push = ["--title", "Push?", "--reject", "Stop", "--approve", "Push", "--from", "CI", "--timeout", "10m"]
    private let fyi = ["--title", "Build passed"]

    private var api: CommandAPI {
        CommandAPI(mac: Mac(), places: model.files, app: ModelApp(model: model), runs: model.runs)
    }

    private func work(_ words: [String]) throws -> CommandAPI.Work {
        try XCTUnwrap(api.work(for: CommandRequest(arguments: ["alert"] + words, folder: folder.path)))
    }

    private func send(_ words: [String]) async throws -> Task<CommandAnswer, Never> {
        let work = try work(words)
        let before = model.alerts.pending.count
        let task = Task { await work() }
        try await wait("the alert") { self.model.alerts.pending.count == before + 1 }
        return task
    }

    private var run: SpotRun? {
        model.runsByID["alerts"]
    }

    private func pages() -> [String] {
        run?.state.face.stack?.pages ?? []
    }

    private func placement() -> SpotPlacement? {
        model.visible.firstIndex { $0.id == "alerts" }.flatMap { index in model.placements.first { $0.index == index } }
    }

    private func openPanel() async throws {
        takeCalls()
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        try await wait("the alerts card") { self.run?.answered != nil }
    }

    private func selectAlerts(pages count: Int) async throws {
        try await wait("\(count) pages") { self.pages().count == count && self.placement() != nil }
        model.selection = .card(try XCTUnwrap(model.visible.firstIndex { $0.id == "alerts" }))
    }

    private func key(_ name: String) -> Bool {
        model.handlePanelKey(ActionKey(name: name))
    }

    func testTheCardIsFirstOnThePanelAndTakesNoRoomUntilAnAlertComes() async throws {
        try await openPanel()
        XCTAssertNil(placement())
        XCTAssertEqual(model.cards.first { $0.isOnPanel }?.id, "alerts")

        let task = try await send(push)

        try await wait("the card") { self.placement()?.size == SpotSize(columns: 4, rows: 2) }
        XCTAssertEqual(placement()?.row, 0)
        XCTAssertEqual(pages().count, 1)
        task.cancel()
        _ = await task.value
        try await wait("the empty card") { self.placement() == nil }
    }

    func testReturnPressesTheMainButtonAndBackspaceTheOtherAndTheProgramGetsIt() async throws {
        try await openPanel()
        let first = try await send(push)
        try await selectAlerts(pages: 1)

        XCTAssertTrue(model.hint.hasPrefix("⏎ Push   ⌫ Stop"), model.hint)
        XCTAssertEqual(model.hintLead, ["10m left · from CI"])
        XCTAssertTrue(key("return"))
        let answer = await first.value
        XCTAssertEqual(answer, CommandAnswer(output: "button=approve\n"))

        let second = try await send(push)
        try await selectAlerts(pages: 1)
        XCTAssertTrue(key("backspace"))
        let rejected = await second.value
        XCTAssertEqual(rejected.output, "button=reject\n")
    }

    func testAnAlertThatOnlyTellsIsDismissedWithBackspace() async throws {
        try await openPanel()
        let told = try await work(fyi)()
        XCTAssertEqual(told, CommandAnswer(output: ""))
        try await selectAlerts(pages: 1)

        XCTAssertTrue(model.hint.hasPrefix("⌫ Dismiss"), model.hint)
        XCTAssertEqual(model.hintLead, [])
        XCTAssertTrue(key("backspace"))

        try await wait("the dismissal") { self.model.alerts.pending.isEmpty }
    }

    func testAnAlertThatWaitsComesFirstAndEachAlertIsAPage() async throws {
        try await openPanel()
        _ = try await work(fyi)()
        let task = try await send(push)

        try await selectAlerts(pages: 2)

        XCTAssertEqual(pages(), model.alerts.pending.map { $0.id.uuidString.lowercased() })
        XCTAssertEqual(model.alerts.pending.first?.title, "Push?")
        task.cancel()
        _ = await task.value
    }

    func testAnOwnViewIsTheWholePageAndItsButtonsTakeTheirKeys() async throws {
        try await openPanel()
        let task = try await send(["--title", "Push?", "--view", "text=words\nvalue=412 tests\n\nbutton=reject\ntitle=Stop\n\nbutton=approve\ntitle=Push\n"])
        try await selectAlerts(pages: 1)
        let id = try XCTUnwrap(pages().first)

        XCTAssertNotNil(run?.state.face.node("\(id).words"))
        XCTAssertNil(run?.state.face.node("\(id).title"))
        XCTAssertTrue(model.hint.hasPrefix("⏎ Push   ⌫ Stop"), model.hint)
        XCTAssertTrue(key("backspace"))

        let answer = await task.value
        XCTAssertEqual(answer.output, "button=reject\n")
    }

    func testAButtonOfAnAlertWithAFormOpensTheFormAndSaveAnswersWithItsFields() async throws {
        try await openPanel()
        let task = try await send(["--title", "Note?", "--form", "field=note\ntitle=Note\n", "--approve", "Push"])
        try await selectAlerts(pages: 1)

        XCTAssertTrue(key("return"))
        try await wait("the form") { self.model.form?.draft.form.title == "Note?" }
        model.setFormValue("Ship it", for: "note")
        model.submitForm()

        let answer = await task.value
        XCTAssertEqual(answer.output, "button=approve\nnote=Ship it\n")
    }

    func testTheSheetWithNoAlertSaysHowToSendOne() async throws {
        try await openPanel()

        model.press("alerts")

        try await wait("the empty page") { self.run?.panel?.tree.node("title")?.block.value("value") == "Nothing waiting" }
        let tree = try XCTUnwrap(run?.panel?.tree)
        XCTAssertNil(run?.sheetState.subtitle)
        XCTAssertNil(tree.node("line"))
        XCTAssertEqual(tree.node("facts")?.children.count, 3)
        XCTAssertNotNil(tree.node("settings"))
    }

    func testAnAlertShowsANotificationWhileTheCardIsOffThePanel() async throws {
        try await openPanel()
        _ = try model.files.config.change { $0.arrangement.set(isOnPanel: false, of: "alerts") }
        await model.reload()

        _ = try await work(fyi + ["--from", "CI"])()

        try await wait("the notification") { self.model.toasts.queue.contains { $0.note.words == "Build passed" } }
        model.toasts.press(try XCTUnwrap(model.toasts.queue.last).id)
        try await wait("the sheet") { self.model.openSheetID == "alerts" }
    }

    func testTheTimelineKeepsEachAlertAndHowItEnded() async throws {
        try await openPanel()
        let task = try await send(push)
        try await selectAlerts(pages: 1)
        XCTAssertTrue(key("return"))
        _ = await task.value

        try await wait("the entry of the answer") {
            self.model.runs.timeline.list(Timeline.Query(spots: ["alerts"]), at: self.clock.time)?.first?.detail == "From CI · You chose Push"
        }
    }
}
