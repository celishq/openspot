import XCTest
@testable import OpenspotCore

final class AlertsTests: PanelCase {
    private let clock = FakeClock()

    override var runClock: RunClock {
        clock.value
    }

    private let push = ["--title", "Push?", "--reject", "Stop", "--approve", "Push"]
    private let comment = ["--title", "Note?", "--form", "field=note\ntitle=Note\n", "--approve", "Push"]
    private let needed = ["--title", "Name?", "--form", "field=name\ntitle=Name\nrequired=true\n", "--approve", "Push"]
    private let clash = [
        "--title", "Same email", "--form", "field=answer\ntype=choice\nvariant=list\n\noption=merge\nparent=answer\ntitle=Merge\n\noption=keep\nparent=answer\ntitle=Keep\n", "--approve", "Send"
    ]

    private func work(_ words: [String], _ flags: [String] = []) throws -> CommandAPI.Work {
        let api = CommandAPI(mac: Mac(), places: model.files, app: ModelApp(model: model), runs: model.runs)
        return try XCTUnwrap(api.work(for: CommandRequest(arguments: ["alert"] + words + flags, folder: folder.path)))
    }

    private func raise(_ words: [String], _ flags: [String] = []) async throws -> Task<CommandAnswer, Never> {
        let work = try work(words, flags)
        let before = model.alerts.stack.alerts.count
        let task = Task { await work() }
        try await wait("the alert") { self.model.alerts.stack.alerts.count == before + 1 }
        return task
    }

    private func rest() {
        clock.advance(by: Alerts.pause)
    }

    private func openPanel() async throws {
        try script("one", toml: "title = 'One'", "true")
        try script("two", toml: "title = 'Two'", "true")
        await model.reload()
        model.isShown = true
        model.panelWillShow()
    }

    private func press(_ button: String) throws {
        model.pressAlert(try XCTUnwrap(model.alerts.shown?.id), button: button)
    }

    private func openShown() async throws {
        model.openAlert()
        try await wait("the sheet") { self.model.transition.phase == .open && self.model.openSheetID == AlertSheet.id && self.model.openParts != nil }
    }

    func testAPressPrintsTheButtonAndTheAlertLeaves() async throws {
        try await openPanel()
        let task = try await raise(push, ["--from", "Claude Code"])
        XCTAssertEqual(model.alerts.shown?.sender, "Claude Code")

        rest()
        try press("approve")

        let answer = await task.value
        XCTAssertEqual(answer, CommandAnswer(output: "button=approve\n"))
        XCTAssertNil(model.alerts.shown)
    }

    private let fyi = ["--title", "Build passed"]

    func testAnAlertWithNoButtonsAnswersItsProgramAtOnceAndStaysUntilItIsDismissed() async throws {
        let answer = try await work(fyi)()
        XCTAssertEqual(answer, CommandAnswer(output: ""))
        XCTAssertEqual(model.alerts.shown?.title, "Build passed")
        try await openPanel()
        XCTAssertEqual(model.hint, "⌫ Dismiss   Esc Close")
        XCTAssertNil(model.hintDue)

        _ = key("return")
        _ = key("backspace")
        XCTAssertNotNil(model.alerts.shown)
        rest()
        _ = key("return")
        XCTAssertNotNil(model.alerts.shown)
        XCTAssertFalse(model.take(.key(ActionKey(name: "backspace"))))
        XCTAssertNotNil(model.alerts.shown)
        XCTAssertTrue(key("backspace"))

        XCTAssertNil(model.alerts.shown)
        XCTAssertFalse(model.showsAlerts)
    }

    func testTheCloseButtonTakesAnAlertWithNoButtonsAway() async throws {
        _ = try await work(fyi)()
        rest()

        model.closeAlert(try XCTUnwrap(model.alerts.shown?.id))

        XCTAssertNil(model.alerts.shown)
    }

    func testAnAlertWithNoButtonsLeavesWhenItsTimeRunsOut() async throws {
        _ = try await work(fyi, ["--timeout", "10m"])()
        try await wait("the limit") { self.clock.isSleeping(for: 600) }

        clock.advance(by: 600)

        try await wait("the empty stack") { self.model.alerts.shown == nil }
    }

    func testThePanelOpensOnAnAlertThatWaitsForAnAnswerFirst() async throws {
        _ = try await work(fyi)()
        let task = try await raise(push)
        XCTAssertEqual(model.alerts.shown?.title, "Build passed")

        try await openPanel()

        XCTAssertEqual(model.alerts.shown?.title, "Push?")
        task.cancel()
        _ = await task.value
    }

    func testClosingAnAlertIsNoAnswer() async throws {
        let task = try await raise(push)
        rest()

        model.closeAlert(try XCTUnwrap(model.alerts.shown?.id))

        let answer = await task.value
        XCTAssertEqual(answer.code, 4)
        XCTAssertEqual(answer.output, "")
    }

    func testAnAlertLeavesWhenItsTimeRunsOut() async throws {
        let task = try await raise(push, ["--timeout", "10m"])
        try await wait("the limit") { self.clock.isSleeping(for: 600) }

        clock.advance(by: 600)

        let answer = await task.value
        XCTAssertEqual(answer, CommandAnswer(errors: "The time ran out before an answer came.\n", code: 5))
        XCTAssertNil(model.alerts.shown)
    }

    func testAnAlertLeavesWhenItsCommandStops() async throws {
        let task = try await raise(push)

        task.cancel()

        let answer = await task.value
        XCTAssertEqual(answer.code, 1)
        XCTAssertEqual(answer.output, "")
        try await wait("the empty stack") { self.model.alerts.shown == nil }
    }

    func testNoTitleOrAWrongTimeShowsNothing() async throws {
        let bare = try await work([])()
        let time = try await work(push, ["--timeout", "soon"])()

        XCTAssertEqual(bare.code, 2)
        XCTAssertEqual(time.code, 2)
        XCTAssertNil(model.alerts.shown)
    }

    func testAPressRightAfterTheShownAlertChangesAnswersNothing() async throws {
        try await openPanel()
        let first = try await raise(push)
        let second = try await raise(push)
        try press("approve")
        XCTAssertEqual(model.alerts.stack.alerts.count, 2)
        rest()

        try press("approve")
        try press("approve")

        _ = await first.value
        XCTAssertEqual(model.alerts.stack.alerts.count, 1)
        rest()
        try press("reject")
        let answer = await second.value
        XCTAssertEqual(answer.output, "button=reject\n")
    }

    func testTheSpotsMoveDownUnderAnAlertAndBackWhenItLeaves() async throws {
        try await openPanel()
        let top = model.panelTop
        let height = model.panelHeight
        let placements = model.placements

        let task = try await raise(push)
        let room = model.alerts.stack.room(columns: model.panel.columns)
        XCTAssertEqual(model.alertPlace.rect.height + SpotTokens.rowGap, room)
        XCTAssertEqual(model.alertPlace.rect.minY, -room)
        XCTAssertGreaterThan(room, 0)
        XCTAssertEqual(model.panelTop, top + room)
        XCTAssertEqual(model.panelHeight, height + room)
        XCTAssertEqual(model.placements, placements)

        rest()
        try press("reject")
        _ = await task.value
        XCTAssertEqual(model.panelTop, top)
        XCTAssertEqual(model.panelHeight, height)
    }

    func testASearchAndTheHubTakeTheAlertsOffAndTheyComeBack() async throws {
        try await openPanel()
        let task = try await raise(push)

        model.search("one")
        XCTAssertFalse(model.showsAlerts)
        model.search("")
        XCTAssertTrue(model.showsAlerts)
        model.arrange()
        XCTAssertFalse(model.showsAlerts)
        model.endArranging(moving: false)
        XCTAssertTrue(model.showsAlerts)

        task.cancel()
        _ = await task.value
    }

    func testTheArrowsTurnTheStackAndLeaveItDownAndUp() async throws {
        let first = try await raise(push)
        let second = try await raise(comment)
        try await openPanel()
        XCTAssertTrue(model.isOnAlerts)
        XCTAssertEqual(model.hint, "←→ Next alert   Esc Close")

        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "right")))
        XCTAssertEqual(model.alerts.shown?.title, "Note?")
        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "down")))
        XCTAssertEqual(model.selectedEntry?.id, model.visible.first?.id)
        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "up")))
        XCTAssertTrue(model.isOnAlerts)
        XCTAssertEqual(model.hint, "←→ Next alert   Esc Close")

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
        XCTAssertEqual(answer.output, "button=approve\n")
    }

    func testReturnOpensAQuestion() async throws {
        let task = try await raise(clash)
        try await openPanel()
        rest()

        XCTAssertTrue(key("return"))

        try await wait("the sheet") { self.model.openSheetID == AlertSheet.id }
        XCTAssertNotNil(model.alerts.shown)
        task.cancel()
        _ = await task.value
    }

    func testBackspacePressesTheFirstOfSeveralButtons() async throws {
        let task = try await raise(push)
        try await openPanel()
        rest()

        XCTAssertTrue(key("backspace"))

        let answer = await task.value
        XCTAssertEqual(answer.output, "button=reject\n")
    }

    func testBackspaceAnswersNeitherASoleButtonNorAQuestion() async throws {
        try await openPanel()
        for frame in [comment, clash] {
            let task = try await raise(frame)
            model.selection = .alerts
            rest()

            XCTAssertFalse(key("backspace"))

            XCTAssertNotNil(model.alerts.shown)
            task.cancel()
            _ = await task.value
        }
    }

    func testAKeyOnASpotAHeldKeyOrAKeyWithOptionAnswersNothing() async throws {
        try await openPanel()
        let task = try await raise(push)
        rest()

        XCTAssertFalse(key("backspace"))
        model.selection = .alerts
        _ = key("return", isRepeat: true)
        _ = key("backspace", isRepeat: true)
        _ = key("return", isPlain: false)
        _ = key("backspace", isPlain: false)

        XCTAssertNotNil(model.alerts.shown)
        task.cancel()
        _ = await task.value
    }

    func testAKeyRightAfterTheAlertComesIntoSightAnswersNothing() async throws {
        let task = try await raise(push)
        rest()
        try await openPanel()

        _ = key("return")
        XCTAssertNotNil(model.alerts.shown)

        model.search("one")
        rest()
        model.search("")
        _ = key("backspace")

        XCTAssertTrue(model.isOnAlerts)
        XCTAssertNotNil(model.alerts.shown)
        task.cancel()
        _ = await task.value
    }

    func testAScriptedKeyOrPressAnswersNothing() async throws {
        try await openPanel()
        let first = try await raise(push)
        model.selection = .alerts
        rest()

        XCTAssertFalse(model.take(.key(ActionKey(name: "return"))))
        XCTAssertFalse(model.take(.key(ActionKey(name: "backspace"))))
        XCTAssertNotNil(model.alerts.shown)
        first.cancel()
        _ = await first.value

        let second = try await raise(clash)
        rest()
        try await openShown()
        XCTAssertFalse(model.take(.press("approve")))
        XCTAssertFalse(model.take(.key(ActionKey(name: "return"))))
        XCTAssertNotNil(model.alerts.shown)
        second.cancel()
        _ = await second.value
    }

    func testTheMenuOfACardDimsTheAlert() async throws {
        try await openPanel()
        let task = try await raise(push)

        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))

        try await wait("the grown menu") { self.model.menuSession?.isGrown == true }
        XCTAssertTrue(model.panelShade.dims(model.alertPlace.index))
        task.cancel()
        _ = await task.value
    }

    func testReturnAnswersNothingWhenNothingIsSelected() async throws {
        try await openPanel()
        let task = try await raise(push)
        model.selection = .nothing
        rest()

        XCTAssertFalse(model.isOnAlerts)
        XCTAssertFalse(key("backspace"))
        XCTAssertNotNil(model.alerts.shown)
        task.cancel()
        _ = await task.value
    }

    func testTheFooterNamesTheKeysOfAnOwnViewSinceItsButtonsShowNone() async throws {
        let task = try await raise(["--title", "Push?", "--view", "button=reject\ntitle=Stop\n\nbutton=approve\ntitle=Push\n"])
        try await openPanel()

        XCTAssertEqual(model.hint, "⏎ Push   ⌫ Stop   Esc Close")
        rest()
        XCTAssertTrue(key("backspace"))
        let answer = await task.value
        XCTAssertEqual(answer.output, "button=reject\n")
    }

    func testTheFooterHoldsTheTimeLeftWhileAnAlertThatWaitsIsSelected() async throws {
        let task = try await raise(push, ["--timeout", "10m"])
        try await openPanel()

        XCTAssertEqual(model.hintDue, clock.time + 600)
        XCTAssertEqual(model.hint, "Esc Close")
        model.moveSelection(dx: 0, dy: 1)
        XCTAssertNil(model.hintDue)
        task.cancel()
        _ = await task.value
    }

    func testTheSelectedAlertNamesTheKeysOfItsButtons() async throws {
        let task = try await raise(push)
        try await openPanel()
        let alert = try XCTUnwrap(model.alerts.shown)

        XCTAssertEqual(alert.buttons.map { $0.key?.label }, ["⌫", "⏎"])
        XCTAssertEqual(try PanelAlert(.init(notice: .init(title: "Note?"), approve: "Push"), at: clock.time).buttons[0].key?.label, "⏎")
        task.cancel()
        _ = await task.value
    }

    func testAnAlertThatArrivesOnAnOpenPanelKeepsTheSelectedCard() async throws {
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
        run.press(try XCTUnwrap(run.panel?.parts.first { $0.id == "approve" }))

        let answer = await task.value
        XCTAssertEqual(answer.output, "button=approve\nanswer=keep\n")
        try await wait("the panel") { self.model.openSheetID == nil && self.model.alerts.shown == nil }
    }

    func testAButtonWaitsForARequiredField() async throws {
        try await openPanel()
        let task = try await raise(needed)
        rest()
        try await openShown()
        let run = try XCTUnwrap(model.openSheet)

        run.press(try XCTUnwrap(run.panel?.parts.first { $0.id == "approve" }))

        try await wait("the fault") { run.failure?.contains("Fill in Name first.") == true }
        XCTAssertNotNil(model.alerts.shown)
        task.cancel()
        _ = await task.value
    }

    func testTheSheetLabelsItsFieldsAndGivesEachOptionItsRow() throws {
        let form = "field=answer\ntype=choice\nvariant=list\n" + (1...4).map { "\noption=o\($0)\nparent=answer\ntitle=O\($0)\n" }.joined() + "\nfield=note\ntitle=Note\n"
        let alert = try PanelAlert(.init(notice: .init(title: "Same email"), approve: "Send", form: form, sender: "Import script"), at: clock.time)

        let sheet = AlertSheet(alert) { _ in }
        let shown = Frame(text: sheet.frame)
        let list = try XCTUnwrap(shown.tree.node("answer"))

        XCTAssertEqual(sheet.spot.name, "Import script")
        XCTAssertEqual(shown.tree.node("openspot.label.note")?.block.value("value"), "Note")
        XCTAssertNil(shown.tree.node("openspot.label.answer"))
        XCTAssertEqual(shown.tree.faults, [])
        XCTAssertEqual(list.naturalSize.height, 4 * SpotTokens.listRow + 3 * SpotTokens.listRowGap)
    }

    func testEscapeGoesFromTheSheetBackToTheAlert() async throws {
        try await openPanel()
        let task = try await raise(comment)
        rest()
        try await openShown()

        XCTAssertTrue(model.handlePanelKey(escape))

        try await wait("the panel") { self.model.openSheetID == nil }
        XCTAssertEqual(model.alerts.shown?.title, "Note?")
        task.cancel()
        _ = await task.value
    }

    private func view(_ value: Int) -> [String] {
        ["--title", "Push?", "--view", "number=n\ntitle=Errors\nvalue=\(value)\n\nbutton=approve\ntitle=Push\n"]
    }

    func testALaterCallWithTheSameIdChangesTheAlertAndTheFirstCallGetsTheAnswer() async throws {
        try await openPanel()
        let first = try await raise(push, ["--id", "deploy"])
        let id = model.alerts.shown?.id

        let later = try await work(view(4), ["--id", "deploy"])()

        XCTAssertEqual(later, CommandAnswer(output: ""))
        XCTAssertEqual(model.alerts.stack.alerts.map(\.id), [id])
        XCTAssertEqual(model.alerts.shown?.face.isOwn, true)
        try press("approve")
        XCTAssertNotNil(model.alerts.shown)
        rest()
        try press("approve")
        let answer = await first.value
        XCTAssertEqual(answer.output, "button=approve\n")
    }

    func testACallThatGivesAWaitlessAlertButtonsWaitsForTheAnswer() async throws {
        _ = try await work(fyi, ["--id", "build"])()

        let task = Task { [work = try work(push, ["--id", "build"])] in await work() }
        try await wait("the question") { self.model.alerts.shown?.waits == true }
        XCTAssertEqual(model.alerts.stack.alerts.count, 1)
        rest()
        try press("approve")

        let answer = await task.value
        XCTAssertEqual(answer.output, "button=approve\n")
    }

    func testAChangedTimeTakesThePlaceOfTheOldLimit() async throws {
        let first = try await raise(push, ["--id", "deploy", "--timeout", "10m"])
        try await wait("the limit") { self.clock.isSleeping(for: 600) }
        _ = try await work(push, ["--id", "deploy", "--timeout", "20m"])()
        try await wait("the new limit") { self.clock.isSleeping(for: 1_200) }

        clock.advance(by: 600)
        XCTAssertNotNil(model.alerts.shown)
        clock.advance(by: 600)

        let answer = await first.value
        XCTAssertEqual(answer.code, 5)
    }

    func testAnOpenSheetStaysWhenOnlyTheViewChangesAndClosesWithNoAnswerWhenTheQuestionDoes() async throws {
        try await openPanel()
        let form = ["--id", "deploy", "--form", "field=note\ntitle=Note\n"]
        let task = try await raise(view(1), form)
        rest()
        try await openShown()
        let run = try XCTUnwrap(model.openSheet)

        _ = try await work(view(2), form)()
        XCTAssertEqual(model.openSheetID, AlertSheet.id)
        _ = try await work(["--title", "Pull?", "--approve", "Pull"], ["--id", "deploy"])()
        run.press(try XCTUnwrap(run.panel?.parts.first { $0.id == "approve" }))

        try await wait("the panel") { self.model.openSheetID == nil && run.calls.isEmpty }
        XCTAssertEqual(model.alerts.shown?.title, "Pull?")
        task.cancel()
        _ = await task.value
    }

    func testRemoveTakesAnAlertAwayAndItsCallFails() async throws {
        let task = try await raise(push, ["--id", "deploy"])

        _ = try await work(["--remove", "other"])()
        XCTAssertNotNil(model.alerts.shown)
        let removed = try await work(["--remove", "deploy"])()

        let answer = await task.value
        XCTAssertEqual(removed, CommandAnswer(output: ""))
        XCTAssertEqual(answer.code, 1)
        XCTAssertNil(model.alerts.shown)
    }

    func testTheTitleIsAFlagOrOneWordAnywhereButNotBoth() async throws {
        let task = try await raise(["Push?", "--approve", "Push"])
        XCTAssertEqual(model.alerts.shown?.title, "Push?")
        XCTAssertEqual(model.alerts.shown?.waits, true)
        task.cancel()
        _ = await task.value

        let api = CommandAPI(mac: Mac(), places: model.files, app: ModelApp(model: model), runs: model.runs)
        for words in [["Push", "this"], ["Push?", "--title", "Pull?"], ["Push?", "--button", "Push"]] {
            XCTAssertTrue(api.call(of: CommandRequest(arguments: ["alert"] + words, folder: folder.path))?.call is CallFault, "\(words)")
        }
    }

    func testAnAlertOfASpotHidesTheSecretsOfItsSettingsInAllThatItShows() async throws {
        try script("deploy", toml: "title = 'Deploy'\n\n[settings]\ntoken = 'secret'", "true")
        let secrets = SecretStore(file: folder.appendingPathComponent("secrets.json"))
        try secrets.keep("k3y-value", key: "token", of: "deploy")
        model.runs.secrets = secrets
        await model.reload()
        let api = CommandAPI(mac: Mac(), places: model.files, app: ModelApp(model: model), runs: model.runs)
        let shown = [
            ["Use k3y-value?", "--detail", "With k3y-value", "--approve", "Send k3y-value", "--reject", "Drop k3y-value", "--form", "field=note\ntitle=k3y-value\n"],
            ["Used", "--view", "text=words\nvalue=k3y-value\n"]
        ]

        for words in shown {
            let work = try XCTUnwrap(api.work(for: CommandRequest(arguments: ["alert"] + words, folder: folder.path, caller: model.runs.callers.issue(for: try XCTUnwrap(model.runs.byID["deploy"]).spot))))
            let task = Task { await work() }
            try await wait("the alert") { self.model.alerts.shown != nil }
            let alert = try XCTUnwrap(model.alerts.shown)
            XCTAssertFalse("\(alert)".contains("k3y-value"), words[0])
            XCTAssertTrue("\(alert.face)".contains("•••"), words[0])
            model.alerts.end(alert.id, .closed)
            _ = await task.value
            try await wait("the empty panel") { self.model.alerts.shown == nil }
        }
    }
}
