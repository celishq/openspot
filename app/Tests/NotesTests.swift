import XCTest
@testable import OpenspotCore

final class NotesTests: PanelCase {
    private let clock = FakeClock()

    override var runClock: RunClock {
        clock.value
    }

    private let push = "frame=\ntitle=Push?\n\nbutton=stop\ntitle=Stop\n\nbutton=push\ntitle=Push\n"
    private let comment = "frame=\ntitle=Note?\n\nfield=note\ntitle=Note\n\nbutton=push\ntitle=Push\n"
    private let needed = "frame=\ntitle=Name?\n\nfield=name\ntitle=Name\nrequired=true\n\nbutton=push\ntitle=Push\n"
    private let clash = "frame=\ntitle=Same email\n\nfield=answer\ntype=choice\nvariant=list\n\noption=merge\nparent=answer\ntitle=Merge\n\noption=keep\nparent=answer\ntitle=Keep\n\nbutton=send\ntitle=Send\n"

    private func work(_ frame: String, _ flags: [String] = []) throws -> CommandAPI.Work {
        let api = CommandAPI(mac: Mac(), places: model.files, app: ModelApp(model: model), runs: model.runs)
        return try XCTUnwrap(api.work(for: CommandRequest(arguments: ["raise"] + flags, folder: folder.path), stdin: DataStream(frame)))
    }

    private func raise(_ frame: String, _ flags: [String] = []) async throws -> Task<CommandAnswer, Never> {
        let work = try work(frame, flags)
        let before = model.notes.stack.notes.count
        let task = Task { await work() }
        try await wait("the note") { self.model.notes.stack.notes.count == before + 1 }
        return task
    }

    private func rest() {
        clock.advance(by: Notes.pause)
    }

    private func openPanel() async throws {
        try script("one", toml: "title = 'One'", "true")
        try script("two", toml: "title = 'Two'", "true")
        await model.reload()
        model.isShown = true
        model.panelWillShow()
    }

    private func press(_ button: String) throws {
        model.answer(try XCTUnwrap(model.notes.shown?.id), pressing: button)
    }

    private func openShown() async throws {
        model.openNote()
        try await wait("the sheet") { self.model.transition.phase == .open && self.model.openSheetID == NoteSheet.id && self.model.openParts != nil }
    }

    func testAPressPrintsTheButtonAndTheNoteLeaves() async throws {
        try await openPanel()
        let task = try await raise(push, ["--from", "Claude Code"])
        XCTAssertEqual(model.notes.shown?.sender, "Claude Code")

        rest()
        try press("push")

        let answer = await task.value
        XCTAssertEqual(answer, CommandAnswer(output: "button=push\n"))
        XCTAssertNil(model.notes.shown)
    }

    private let news = "frame=\ntitle=Build passed\n"

    func testNewsAnswersItsProgramAtOnceAndStaysUntilItIsDismissed() async throws {
        let answer = try await work(news)()
        XCTAssertEqual(answer, CommandAnswer(output: ""))
        XCTAssertEqual(model.notes.shown?.title, "Build passed")
        try await openPanel()

        _ = key("return")
        _ = key("backspace")
        XCTAssertNotNil(model.notes.shown)
        rest()
        _ = key("return")
        XCTAssertNotNil(model.notes.shown)
        XCTAssertFalse(model.take(.key(ActionKey(name: "backspace"))))
        XCTAssertNotNil(model.notes.shown)
        XCTAssertTrue(key("backspace"))

        XCTAssertNil(model.notes.shown)
        XCTAssertFalse(model.showsNotes)
    }

    func testTheCloseButtonTakesNewsAway() async throws {
        _ = try await work(news)()
        rest()

        model.closeNote(try XCTUnwrap(model.notes.shown?.id))

        XCTAssertNil(model.notes.shown)
    }

    func testNewsLeavesWhenItsTimeRunsOut() async throws {
        _ = try await work(news, ["--timeout", "10m"])()
        try await wait("the limit") { self.clock.isSleeping(for: 600) }

        clock.advance(by: 600)

        try await wait("the empty stack") { self.model.notes.shown == nil }
    }

    func testThePanelOpensOnANoteThatWaitsForAnAnswerBeforeNews() async throws {
        _ = try await work(news)()
        let task = try await raise(push)
        XCTAssertEqual(model.notes.shown?.title, "Build passed")

        try await openPanel()

        XCTAssertEqual(model.notes.shown?.title, "Push?")
        task.cancel()
        _ = await task.value
    }

    func testClosingANoteIsNoAnswer() async throws {
        let task = try await raise(push)
        rest()

        model.closeNote(try XCTUnwrap(model.notes.shown?.id))

        let answer = await task.value
        XCTAssertEqual(answer.code, 4)
        XCTAssertEqual(answer.output, "")
    }

    func testANoteLeavesWhenItsTimeRunsOut() async throws {
        let task = try await raise(push, ["--timeout", "10m"])
        try await wait("the limit") { self.clock.isSleeping(for: 600) }

        clock.advance(by: 600)

        let answer = await task.value
        XCTAssertEqual(answer, CommandAnswer(errors: "No answer came in 10m.\n", code: 5))
        XCTAssertNil(model.notes.shown)
    }

    func testANoteLeavesWhenItsCommandStops() async throws {
        let task = try await raise(push)

        task.cancel()

        let answer = await task.value
        XCTAssertEqual(answer.code, 1)
        XCTAssertEqual(answer.output, "")
        try await wait("the empty stack") { self.model.notes.shown == nil }
    }

    func testAWrongFrameOrTimeShowsNothing() async throws {
        let frame = try await work("frame=\n")()
        let time = try await work(push, ["--timeout", "soon"])()

        XCTAssertEqual(frame.code, 2)
        XCTAssertEqual(time.code, 2)
        XCTAssertNil(model.notes.shown)
    }

    func testAPressRightAfterTheShownNoteChangesAnswersNothing() async throws {
        try await openPanel()
        let first = try await raise(push)
        let second = try await raise(push)
        try press("push")
        XCTAssertEqual(model.notes.stack.notes.count, 2)
        rest()

        try press("push")
        try press("push")

        _ = await first.value
        XCTAssertEqual(model.notes.stack.notes.count, 1)
        rest()
        try press("stop")
        let answer = await second.value
        XCTAssertEqual(answer.output, "button=stop\n")
    }

    func testTheSpotsMoveDownUnderANoteAndBackWhenItLeaves() async throws {
        try await openPanel()
        let top = model.panelTop
        let height = model.panelHeight
        let placements = model.placements

        let task = try await raise(push)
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

    func testASearchAndTheHubTakeTheNotesOffAndTheyComeBack() async throws {
        try await openPanel()
        let task = try await raise(push)

        model.search("one")
        XCTAssertFalse(model.showsNotes)
        model.search("")
        XCTAssertTrue(model.showsNotes)
        model.arrange()
        XCTAssertFalse(model.showsNotes)
        model.endArranging(moving: false)
        XCTAssertTrue(model.showsNotes)

        task.cancel()
        _ = await task.value
    }

    func testTheArrowsTurnTheStackAndLeaveItDownAndUp() async throws {
        let first = try await raise(push)
        let second = try await raise(comment)
        try await openPanel()
        XCTAssertTrue(model.isOnNotes)
        XCTAssertEqual(model.hint, "←→ Next note   Esc Close")

        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "right")))
        XCTAssertEqual(model.notes.shown?.title, "Note?")
        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "down")))
        XCTAssertEqual(model.selectedEntry?.id, model.visible.first?.id)
        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "up")))
        XCTAssertTrue(model.isOnNotes)
        XCTAssertEqual(model.hint, "←→ Next note   Esc Close")

        first.cancel()
        second.cancel()
        _ = await (first.value, second.value)
    }

    private func key(_ name: String, isPlain: Bool = true, isRepeat: Bool = false) -> Bool {
        model.handlePanelKey(ActionKey(name: name, isRepeat: isRepeat), isPlain: isPlain)
    }

    func testReturnPressesTheMainButton() async throws {
        let task = try await raise(push)
        try await openPanel()
        rest()

        XCTAssertTrue(key("return"))

        let answer = await task.value
        XCTAssertEqual(answer.output, "button=push\n")
    }

    func testReturnOpensAQuestion() async throws {
        let task = try await raise(clash)
        try await openPanel()
        rest()

        XCTAssertTrue(key("return"))

        try await wait("the sheet") { self.model.openSheetID == NoteSheet.id }
        XCTAssertNotNil(model.notes.shown)
        task.cancel()
        _ = await task.value
    }

    func testBackspacePressesTheFirstOfSeveralButtons() async throws {
        let task = try await raise(push)
        try await openPanel()
        rest()

        XCTAssertTrue(key("backspace"))

        let answer = await task.value
        XCTAssertEqual(answer.output, "button=stop\n")
    }

    func testBackspaceAnswersNeitherASoleButtonNorAQuestion() async throws {
        try await openPanel()
        for frame in [comment, clash] {
            let task = try await raise(frame)
            model.selection = .notes
            rest()

            XCTAssertFalse(key("backspace"))

            XCTAssertNotNil(model.notes.shown)
            task.cancel()
            _ = await task.value
        }
    }

    func testAKeyOnASpotAHeldKeyOrAKeyWithOptionAnswersNothing() async throws {
        try await openPanel()
        let task = try await raise(push)
        rest()

        XCTAssertFalse(key("backspace"))
        model.selection = .notes
        _ = key("return", isRepeat: true)
        _ = key("backspace", isRepeat: true)
        _ = key("return", isPlain: false)
        _ = key("backspace", isPlain: false)

        XCTAssertNotNil(model.notes.shown)
        task.cancel()
        _ = await task.value
    }

    func testAKeyRightAfterTheNoteComesIntoSightAnswersNothing() async throws {
        let task = try await raise(push)
        rest()
        try await openPanel()

        _ = key("return")
        XCTAssertNotNil(model.notes.shown)

        model.search("one")
        rest()
        model.search("")
        _ = key("backspace")

        XCTAssertTrue(model.isOnNotes)
        XCTAssertNotNil(model.notes.shown)
        task.cancel()
        _ = await task.value
    }

    func testAScriptedKeyOrPressAnswersNothing() async throws {
        try await openPanel()
        let first = try await raise(push)
        model.selection = .notes
        rest()

        XCTAssertFalse(model.take(.key(ActionKey(name: "return"))))
        XCTAssertFalse(model.take(.key(ActionKey(name: "backspace"))))
        XCTAssertNotNil(model.notes.shown)
        first.cancel()
        _ = await first.value

        let second = try await raise(clash)
        rest()
        try await openShown()
        XCTAssertFalse(model.take(.press("send")))
        XCTAssertFalse(model.take(.key(ActionKey(name: "return"))))
        XCTAssertNotNil(model.notes.shown)
        second.cancel()
        _ = await second.value
    }

    func testTheMenuOfACardDimsTheNote() async throws {
        try await openPanel()
        let task = try await raise(push)

        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))

        try await wait("the grown menu") { self.model.menuSession?.isGrown == true }
        XCTAssertTrue(model.panelShade.dims(model.notePlace.index))
        task.cancel()
        _ = await task.value
    }

    func testReturnAnswersNothingWhenNothingIsSelected() async throws {
        try await openPanel()
        let task = try await raise(push)
        model.selected = nil
        rest()

        XCTAssertFalse(model.isOnNotes)
        XCTAssertFalse(key("backspace"))
        XCTAssertNotNil(model.notes.shown)
        task.cancel()
        _ = await task.value
    }

    func testTheSelectedNoteNamesTheKeysOfItsButtons() async throws {
        let task = try await raise(push)
        try await openPanel()
        let note = try XCTUnwrap(model.notes.shown)

        XCTAssertEqual(note.buttons.map { $0.key?.label }, ["⌫", "⏎"])
        XCTAssertEqual(try PanelNote(frame: comment, sender: nil, lasts: 60, at: clock.time).buttons[0].key?.label, "⏎")
        task.cancel()
        _ = await task.value
    }

    func testANoteThatArrivesOnAnOpenPanelKeepsTheSelectedCard() async throws {
        try await openPanel()
        let selected = model.selectedEntry?.id

        let task = try await raise(push)

        XCTAssertEqual(model.selectedEntry?.id, selected)
        task.cancel()
        _ = await task.value
    }

    func testAQuestionOpensAsASheetAndPrintsTheButtonThenTheChoice() async throws {
        try await openPanel()
        let task = try await raise(clash)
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
        try await wait("the panel") { self.model.openSheetID == nil && self.model.notes.shown == nil }
    }

    func testAButtonWaitsForARequiredField() async throws {
        try await openPanel()
        let task = try await raise(needed)
        rest()
        try await openShown()
        let run = try XCTUnwrap(model.openSheet)

        run.press(try XCTUnwrap(run.panel?.parts.first { $0.id == "push" }))

        try await wait("the fault") { run.failure?.contains("Fill in Name first.") == true }
        XCTAssertNotNil(model.notes.shown)
        task.cancel()
        _ = await task.value
    }

    func testTheSheetLabelsItsFieldsAndGivesEachOptionItsRow() throws {
        let frame = "frame=\ntitle=Same email\n\nfield=answer\ntype=choice\nvariant=list\n" + (1...4).map { "\noption=o\($0)\nparent=answer\ntitle=O\($0)\n" }.joined() + "\nfield=note\ntitle=Note\n\nbutton=send\ntitle=Send\n"
        let note = try PanelNote(frame: frame, sender: "Import script", lasts: 60, at: clock.time)

        let sheet = NoteSheet(note) { _, _ in }
        let shown = Frame(text: sheet.frame)
        let list = try XCTUnwrap(shown.tree.node("answer"))

        XCTAssertEqual(sheet.spot.name, "Import script")
        XCTAssertEqual(shown.tree.node("openspot.label.note")?.block.value("value"), "Note")
        XCTAssertNil(shown.tree.node("openspot.label.answer"))
        XCTAssertEqual(shown.tree.faults, [])
        XCTAssertEqual(list.naturalSize.height, 4 * SpotTokens.listRow + 3 * SpotTokens.listRowGap)
    }

    func testEscapeGoesFromTheSheetBackToTheNote() async throws {
        try await openPanel()
        let task = try await raise(comment)
        rest()
        try await openShown()

        XCTAssertTrue(model.handlePanelKey(escape))

        try await wait("the panel") { self.model.openSheetID == nil }
        XCTAssertEqual(model.notes.shown?.title, "Note?")
        task.cancel()
        _ = await task.value
    }
}
