import XCTest
@testable import OpenspotCore

final class PanelRequestsTests: PanelCase {
    private let clock = FakeClock()

    override var runClock: RunClock {
        clock.value
    }

    private let push = "frame=\ntitle=Push?\n\nbutton=stop\ntitle=Stop\n\nbutton=push\ntitle=Push\n"
    private let note = "frame=\ntitle=Note?\n\nfield=note\ntitle=Note\n\nbutton=push\ntitle=Push\n"
    private let needed = "frame=\ntitle=Name?\n\nfield=name\ntitle=Name\nrequired=true\n\nbutton=push\ntitle=Push\n"
    private let clash = "frame=\ntitle=Same email\n\nfield=answer\ntype=choice\nvariant=list\n\noption=merge\nparent=answer\ntitle=Merge\n\noption=keep\nparent=answer\ntitle=Keep\n\nbutton=send\ntitle=Send\n"

    private func work(_ frame: String, _ flags: [String] = []) throws -> CommandAPI.Work {
        let api = CommandAPI(mac: Mac(), places: model.files, app: ModelApp(model: model), runs: model.runs)
        return try XCTUnwrap(api.work(for: CommandRequest(arguments: ["ask"] + flags, folder: folder.path), stdin: DataStream(frame)))
    }

    private func ask(_ frame: String, _ flags: [String] = []) async throws -> Task<CommandAnswer, Never> {
        let work = try work(frame, flags)
        let before = model.requests.requests.count
        let task = Task { await work() }
        try await wait("the request") { self.model.requests.requests.count == before + 1 }
        return task
    }

    private func rest() {
        clock.advance(by: SpotsModel.requestPause)
    }

    private func openPanel() async throws {
        try script("one", toml: "title = 'One'", "true")
        try script("two", toml: "title = 'Two'", "true")
        await model.reload()
        model.isShown = true
        model.panelWillShow()
    }

    private func press(_ button: String) throws {
        model.answer(try XCTUnwrap(model.requests.shown?.id), pressing: button)
    }

    private func openShown() async throws {
        model.openRequest()
        try await wait("the sheet") { self.model.transition.phase == .open && self.model.openSheetID == RequestSheet.id && self.model.openParts != nil }
    }

    func testAPressPrintsTheButtonAndTheRequestLeaves() async throws {
        try await openPanel()
        let task = try await ask(push, ["--from", "Claude Code"])
        XCTAssertEqual(model.requests.shown?.sender, "Claude Code")

        rest()
        try press("push")

        let answer = await task.value
        XCTAssertEqual(answer, CommandAnswer(output: "button=push\n"))
        XCTAssertNil(model.requests.shown)
    }

    func testClosingARequestIsNoAnswer() async throws {
        let task = try await ask(push)
        rest()

        model.closeRequest(try XCTUnwrap(model.requests.shown?.id))

        let answer = await task.value
        XCTAssertEqual(answer.code, 4)
        XCTAssertEqual(answer.output, "")
    }

    func testARequestLeavesWhenItsTimeRunsOut() async throws {
        let task = try await ask(push, ["--timeout", "10m"])
        try await wait("the limit") { self.clock.isSleeping(for: 600) }

        clock.advance(by: 600)

        let answer = await task.value
        XCTAssertEqual(answer, CommandAnswer(errors: "No answer came in 10m.\n", code: 5))
        XCTAssertNil(model.requests.shown)
    }

    func testARequestLeavesWhenItsCommandStops() async throws {
        let task = try await ask(push)

        task.cancel()

        let answer = await task.value
        XCTAssertEqual(answer.code, 1)
        XCTAssertEqual(answer.output, "")
        try await wait("the empty stack") { self.model.requests.shown == nil }
    }

    func testAWrongFrameOrTimeShowsNothing() async throws {
        let frame = try await work("frame=\ntitle=Push?\n")()
        let time = try await work(push, ["--timeout", "soon"])()

        XCTAssertEqual(frame.code, 2)
        XCTAssertEqual(time.code, 2)
        XCTAssertNil(model.requests.shown)
    }

    func testAPressRightAfterTheShownRequestChangesAnswersNothing() async throws {
        try await openPanel()
        let first = try await ask(push)
        let second = try await ask(push)
        try press("push")
        XCTAssertEqual(model.requests.requests.count, 2)
        rest()

        try press("push")
        try press("push")

        _ = await first.value
        XCTAssertEqual(model.requests.requests.count, 1)
        rest()
        try press("stop")
        let answer = await second.value
        XCTAssertEqual(answer.output, "button=stop\n")
    }

    func testTheSpotsMoveDownUnderARequestAndBackWhenItLeaves() async throws {
        try await openPanel()
        let top = model.panelTop
        let height = model.panelHeight
        let placements = model.placements

        let task = try await ask(push)
        let room = SpotTokens.height(rows: 2) + SpotTokens.rowGap
        XCTAssertEqual(model.panelTop, top + room)
        XCTAssertEqual(model.panelHeight, height + room)
        XCTAssertEqual(model.placements, placements)

        rest()
        try press("stop")
        _ = await task.value
        XCTAssertEqual(model.panelTop, top)
        XCTAssertEqual(model.panelHeight, height)
    }

    func testASearchAndTheHubTakeTheRequestsOffAndTheyComeBack() async throws {
        try await openPanel()
        let task = try await ask(push)

        model.search("one")
        XCTAssertFalse(model.showsRequests)
        model.search("")
        XCTAssertTrue(model.showsRequests)
        model.arrange()
        XCTAssertFalse(model.showsRequests)
        model.endArranging(moving: false)
        XCTAssertTrue(model.showsRequests)

        task.cancel()
        _ = await task.value
    }

    func testTheArrowsTurnTheStackAndLeaveItDownAndUp() async throws {
        let first = try await ask(push)
        let second = try await ask(note)
        try await openPanel()
        XCTAssertTrue(model.isOnRequests)
        XCTAssertEqual(model.hint, "←→ Next request   Esc Close")

        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "right")))
        XCTAssertEqual(model.requests.shown?.title, "Note?")
        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "down")))
        XCTAssertEqual(model.selectedEntry?.id, model.visible.first?.id)
        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "up")))
        XCTAssertTrue(model.isOnRequests)
        XCTAssertEqual(model.hint, "←→ Next request   ⏎ Open   Esc Close")

        first.cancel()
        second.cancel()
        _ = await (first.value, second.value)
    }

    func testReturnNeverAnswersARequest() async throws {
        let task = try await ask(push)
        try await openPanel()
        rest()

        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "return")))

        XCTAssertNotNil(model.requests.shown)
        XCTAssertNil(model.openSheetID)
        task.cancel()
        _ = await task.value
    }

    func testARequestThatArrivesOnAnOpenPanelKeepsTheSelectedCard() async throws {
        try await openPanel()
        let selected = model.selectedEntry?.id

        let task = try await ask(push)

        XCTAssertEqual(model.selectedEntry?.id, selected)
        task.cancel()
        _ = await task.value
    }

    func testAQuestionOpensAsASheetAndPrintsTheButtonThenTheChoice() async throws {
        try await openPanel()
        let task = try await ask(clash)
        rest()
        try await openShown()
        let run = try XCTUnwrap(model.openSheet)
        XCTAssertEqual(run.panel?.inputs, [.init(key: "answer", value: "merge")])
        XCTAssertEqual(model.escapeWords, "Back")

        run.set(try XCTUnwrap(run.panel?.parts.first { $0.id == "answer" }), to: "keep")
        try await wait("the kept choice") { run.calls.isEmpty }
        run.press(try XCTUnwrap(run.panel?.parts.first { $0.id == "send" }))

        let answer = await task.value
        XCTAssertEqual(answer.output, "button=send\nanswer=keep\n")
        try await wait("the panel") { self.model.openSheetID == nil && self.model.requests.shown == nil }
    }

    func testAButtonWaitsForARequiredField() async throws {
        try await openPanel()
        let task = try await ask(needed)
        rest()
        try await openShown()
        let run = try XCTUnwrap(model.openSheet)

        run.press(try XCTUnwrap(run.panel?.parts.first { $0.id == "push" }))

        try await wait("the fault") { run.failure?.contains("Fill in Name first.") == true }
        XCTAssertNotNil(model.requests.shown)
        task.cancel()
        _ = await task.value
    }

    func testTheSheetLabelsItsFieldsAndGivesEachOptionItsRow() throws {
        let frame = "frame=\ntitle=Same email\n\nfield=answer\ntype=choice\nvariant=list\n" + (1...4).map { "\noption=o\($0)\nparent=answer\ntitle=O\($0)\n" }.joined() + "\nfield=note\ntitle=Note\n\nbutton=send\ntitle=Send\n"
        let request = try PanelRequest(frame: frame, sender: "Import script", lasts: 60, at: clock.time)

        let sheet = RequestSheet(request) { _, _ in }
        let shown = Frame(text: sheet.frame)
        let list = try XCTUnwrap(shown.tree.node("answer"))

        XCTAssertEqual(sheet.spot.name, "Import script")
        XCTAssertEqual(shown.tree.node("openspot.label.note")?.block.value("value"), "Note")
        XCTAssertNil(shown.tree.node("openspot.label.answer"))
        XCTAssertEqual(shown.tree.faults, [])
        XCTAssertGreaterThanOrEqual(list.style.resolved(for: [.sheet]).height?.points(of: 0) ?? 0, 4 * SpotTokens.listRow + 3 * SpotTokens.listRowGap)
    }

    func testEscapeGoesFromTheSheetBackToTheRequest() async throws {
        try await openPanel()
        let task = try await ask(note)
        rest()
        try await openShown()

        XCTAssertTrue(model.handlePanelKey(escape))

        try await wait("the panel") { self.model.openSheetID == nil }
        XCTAssertEqual(model.requests.shown?.title, "Note?")
        task.cancel()
        _ = await task.value
    }
}
