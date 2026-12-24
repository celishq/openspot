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

    private let push = ["title=Push?", "reject=Stop", "approve=Push", "from=CI", "timeout=10m"]
    private let fyi = ["title=Build passed"]

    private func call(_ arguments: [String]) async throws -> CommandAnswer {
        let api = try XCTUnwrap(model.runs.api)
        let request = CommandRequest(arguments: arguments, folder: folder.path)
        let parsed = api.admit(try XCTUnwrap(api.call(of: request)), request: request)
        let work = try XCTUnwrap(api.work(for: parsed, request: request))
        return await work()
    }

    private func alerts(_ words: [String]) async throws -> CommandAnswer {
        try await call(["spot", "run", "alerts"] + words)
    }

    private func tell(_ inputs: [String]) async throws -> String {
        let sent = try await alerts(["add"] + inputs)
        XCTAssertEqual(sent.code, 0, sent.errors)
        return try XCTUnwrap(values(of: sent)["id"]?.first, sent.output)
    }

    private func ask(_ inputs: [String], id: String) async throws -> Task<CommandAnswer, Error> {
        let asked = Task { try await self.alerts(["add", "id=\(id)"] + inputs) }
        try await wait("the alert \(id) waits", asking: { self.values(of: try await self.alerts(["list"]))["id"]?.contains(id) == true })
        return asked
    }

    private func values(of answer: CommandAnswer) -> [String: [String]] {
        Dictionary(grouping: Frame(text: answer.output).outputs, by: \.key).mapValues { $0.map(\.value) }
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

    private func openPanel(mac: Mac = Mac()) async throws {
        takeCalls(mac: mac)
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        try await wait("the alerts card") { self.run?.shownAnswer?.time != nil }
    }

    private func selectAlerts(pages count: Int) async throws {
        try await wait("\(count) pages") { self.pages().count == count && self.placement() != nil }
        model.selection = .card(try XCTUnwrap(model.visible.firstIndex { $0.id == "alerts" }))
    }

    private func key(_ name: String, isCommand: Bool = false) -> Bool {
        model.handlePanelKey(ActionKey(name: name, isCommand: isCommand))
    }

    private func listed(_ run: String) -> SpotItem? {
        model.openItems?.shown.first { $0.run == run }
    }

    private func sheetPart(_ id: String) -> SpotPart? {
        model.openParts?.parts.first { $0.id == id }
    }

    func testAnAddPutsTheCardFirstOnThePanelAndItTakesNoRoomUntilThen() async throws {
        try await openPanel()
        XCTAssertNil(placement())
        XCTAssertEqual(model.cards.first { $0.isOnPanel }?.id, "alerts")

        let asked = try await ask(push, id: "push")

        try await wait("the card") { self.placement()?.size == SpotSize(columns: 4, rows: 2) }
        XCTAssertEqual(placement()?.row, 0)
        XCTAssertEqual(pages(), ["local.push"])
        asked.cancel()
    }

    func testAnAskKeepsItsCallOpenUntilCommandReturnOrBackspaceAnswersAndThenPrintsTheButton() async throws {
        try await openPanel()
        let first = try await ask(push, id: "first")
        try await selectAlerts(pages: 1)

        XCTAssertFalse(model.hint.text.contains("⌘⏎") || model.hint.text.contains("⌫"), model.hint.text)
        XCTAssertEqual(model.hintLead, [])
        XCTAssertTrue(key("return", isCommand: true))
        let approved = try await first.value
        XCTAssertEqual(approved.code, 0, approved.errors)
        XCTAssertEqual(values(of: approved), ["button": ["approve"]])

        let second = try await ask(push, id: "second")
        try await selectAlerts(pages: 1)
        XCTAssertTrue(key("backspace"))
        let rejected = try await second.value
        XCTAssertEqual(values(of: rejected), ["button": ["reject"]])
    }

    func testTheCardOfAnAskThatASpotWaitsOnShowsNoWork() async throws {
        try """
        export default {
          async go(input, env) {
            env.alerts.add({ title: "Ship?", approve: "Ship", id: "ship" }).catch(() => {})
            env.alerts.add({ title: "Tag?", approve: "Tag", id: "tag" }).catch(() => {})
            return {}
          },
        }
        """.writeInline(to: spots.spotFile("deploy", extension: "js"), toml: "title = 'Deploy'\n[bindings]\nalerts = { spot = \"alerts\" }\n[actions.go]\n")
        try await openPanel()
        _ = try await model.runs.answer(of: try XCTUnwrap(run(of: "deploy")?.spot), "go", limit: 60)
        try await wait("both asks") { self.pages().count == 2 && self.run?.calls.filter { $0.kind == .wait }.count == 2 }
        clock.advance(by: 2)

        _ = try await alerts(["remove", "id=tag"])
        try await wait("only the first call") { self.run?.calls.filter { $0.kind == .wait }.count == 1 }

        XCTAssertEqual(model.visible.first { $0.id == "alerts" }?.isActive, false)
        XCTAssertNil(model.runs.runningSummary)
    }

    func testAnAnswerThatEmptiesTheCardKeepsItsAlertOnTheCardUntilTheCardHasLeft() async throws {
        try await openPanel()
        for (id, isCommand) in [("cancel", false), ("main", true)] {
            let asked = try await ask(push, id: id)
            try await selectAlerts(pages: 1)
            host.heldEnds = []

            XCTAssertTrue(key(isCommand ? "return" : "backspace", isCommand: isCommand))
            _ = try await asked.value
            try await wait("the card leaves") { self.placement() == nil }

            XCTAssertEqual(value("local.\(id).title"), "Push?")
            let ends = try XCTUnwrap(host.heldEnds)
            host.heldEnds = nil
            ends.forEach { $0() }
            XCTAssertNil(run?.state.face.node("local.\(id).title"))
        }
    }

    func testAnAnswerToTheFirstOfTwoAsksShowsTheSecondWithNoEmptyFaceBetween() async throws {
        try await openPanel()
        let first = try await ask(push, id: "first")
        let second = try await ask(push, id: "second")
        try await selectAlerts(pages: 2)
        let run = try XCTUnwrap(run)
        nonisolated(unsafe) var drawn: [Bool] = []
        nonisolated(unsafe) var watch: () -> Void = {}
        watch = {
            withObservationTracking { _ = run.state } onChange: {
                Task { @MainActor in
                    drawn.append(run.state.face.draws(on: SpotSize(columns: 4, rows: 2)))
                    watch()
                }
            }
        }
        watch()

        XCTAssertTrue(key("backspace"))
        _ = try await first.value
        try await wait("the second page") { self.pages() == ["local.second"] }

        XCTAssertNotNil(placement())
        XCTAssertFalse(drawn.isEmpty)
        XCTAssertFalse(drawn.contains(false), "\(drawn)")
        second.cancel()
    }

    private func value(_ id: String) -> String? {
        run?.state.face.node(id)?.block.value("value")
    }

    private func classes(_ id: String) -> String {
        run?.state.face.node(id)?.block.value("class") ?? ""
    }

    func testAnAskWithNoIconStartsItsHeadLineWithItsSenderAndShowsItsTimeInAPill() async throws {
        try await openPanel()
        let asked = try await ask(push + ["detail=14 commits"], id: "push")
        try await selectAlerts(pages: 1)

        XCTAssertNil(run?.state.face.node("local.push.head.icon"))
        XCTAssertEqual(value("local.push.head.from"), "CI")
        XCTAssertEqual(value("local.push.head.time"), "10 min")
        XCTAssertTrue(classes("local.push.head.time").contains("rounded-full"))
        XCTAssertNil(run?.state.face.node("local.push.head.time")?.block.value("color"))
        XCTAssertEqual(value("local.push.title"), "Push?")
        XCTAssertEqual(run?.state.face.node("local.push.title")?.parent, "local.push.top")
        XCTAssertTrue(classes("local.push.title").contains("font-semibold"))
        XCTAssertFalse(classes("local.push.title").contains("font-heading"))
        XCTAssertEqual(value("local.push.detail"), "14 commits")
        XCTAssertEqual(model.hintLead, [])
        XCTAssertFalse(model.hint.text.contains("left"), model.hint.text)
        asked.cancel()
    }

    func testAnAskThatNamesNoSenderShowsItsQuestionOnItsHeadLineBesideItsTime() async throws {
        try await openPanel()
        let asked = try await ask(["title=Push?", "approve=Push", "timeout=10m"], id: "bare")
        try await selectAlerts(pages: 1)

        XCTAssertNil(run?.state.face.node("local.bare.head.who"))
        XCTAssertEqual(run?.state.face.node("local.bare.title")?.parent, "local.bare.head")
        XCTAssertEqual(run?.state.face.node("local.bare.head")?.children, ["local.bare.title", "local.bare.head.time"])
        asked.cancel()
    }

    func testTheTimeOfAnAskInItsLastMinuteSaysLessThanAMinuteInTheWarningColour() async throws {
        try await openPanel()
        let asked = try await ask(["title=Push?", "approve=Push", "icon=📦", "timeout=40s"], id: "soon")
        try await selectAlerts(pages: 1)

        XCTAssertEqual(value("local.soon.head.icon"), "📦")
        XCTAssertEqual(value("local.soon.head.time"), "<1 min")
        XCTAssertEqual(run?.state.face.node("local.soon.head.time")?.block.value("color"), "warn")
        XCTAssertNil(run?.state.face.node("local.soon.head.from"))
        asked.cancel()
    }

    func testAQuestionTooLongForOneLineLeavesItsDetailToTheSheet() async throws {
        try await openPanel()
        let asked = try await ask(["title=Run the 2 pending migrations on the production database now?", "detail=2 migrations", "approve=Run"], id: "long")
        try await selectAlerts(pages: 1)

        XCTAssertTrue(classes("local.long.title").contains("line-clamp-2"))
        XCTAssertNil(run?.state.face.node("local.long.detail"))
        asked.cancel()
    }

    func testATellBesideAnAskShowsNoButtonOfItsOwn() async throws {
        try await openPanel()
        let id = try await tell(fyi + ["from=CI"])
        let asked = try await ask(push, id: "push")
        try await selectAlerts(pages: 2)

        XCTAssertEqual(placement()?.size, SpotSize(columns: 4, rows: 2))
        XCTAssertEqual(value("local.\(id).title"), "Build passed")
        XCTAssertEqual(value("local.\(id).head.time"), "just now")
        XCTAssertEqual(run?.state.face.shown(in: Style.Variant.card(SpotSize(columns: 4, rows: 2)), page: 1).contains("local.\(id).dismiss"), false)
        asked.cancel()
    }

    func testAnAlertThatOnlyTellsIsAsTallAsAnAskAndHoldsItsWordsThatBackspaceDismisses() async throws {
        try await openPanel()
        let id = try await tell(fyi)
        try await selectAlerts(pages: 1)

        XCTAssertEqual(placement()?.size, SpotSize(columns: 4, rows: 2))
        XCTAssertEqual(run?.state.face.shown(in: Style.Variant.card(SpotSize(columns: 4, rows: 2)), page: 0).contains("local.\(id).dismiss"), false)
        XCTAssertEqual(value("local.\(id).head.time"), "just now")
        XCTAssertEqual(value("local.\(id).title"), "Build passed")
        XCTAssertTrue(model.hint.text.hasPrefix("⌫ Dismiss"), model.hint.text)
        XCTAssertEqual(model.hintLead, [])
        XCTAssertTrue(key("backspace"))

        let listed = try await alerts(["list"])
        XCTAssertNil(values(of: listed)["id"])
        try await wait("the empty card") { self.placement() == nil }
    }

    func testAnAskComesBeforeATellAndListGivesTheirIdsInThatOrder() async throws {
        try await openPanel()
        let tell = try await tell(fyi)
        let asked = try await ask(push, id: "push")

        try await selectAlerts(pages: 2)

        XCTAssertEqual(pages(), ["local.push", "local.\(tell)"])
        let listed = try await alerts(["list"])
        XCTAssertEqual(values(of: listed)["id"], ["push", tell])
        asked.cancel()
    }

    func testAnOwnViewIsTheWholePageAndItsButtonsTakeTheirKeys() async throws {
        try await openPanel()
        let asked = try await ask(["title=Push?", "view=text=words\nvalue=412 tests\n\nbutton=reject\ntitle=Stop\n\nbutton=approve\ntitle=Push\n"], id: "own")
        try await selectAlerts(pages: 1)

        XCTAssertNotNil(run?.state.face.node("local.own.words"))
        XCTAssertNil(run?.state.face.node("local.own.title"))
        XCTAssertTrue(model.hint.text.hasPrefix("⌘⏎ Push   ⌫ Stop"), model.hint.text)
        XCTAssertTrue(key("backspace"))

        let rejected = try await asked.value
        XCTAssertEqual(values(of: rejected), ["button": ["reject"]])
    }

    func testAViewTooLongForTheCardShowsOnItsSheetPageAndTheCardOpensIt() async throws {
        try await openPanel()
        let asked = try await ask(["title=Push?", "view=text=words\nvalue=412 tests\n\ntext=more\nvalue=3 files\n\nbutton=reject\ntitle=Stop\n\nbutton=approve\ntitle=Push\n"], id: "own")
        try await selectAlerts(pages: 1)

        XCTAssertEqual(placement()?.size, SpotSize(columns: 4, rows: 2))
        XCTAssertEqual(value("local.own.title"), "Push?")
        XCTAssertNil(run?.state.face.node("local.own.words"))
        XCTAssertNil(run?.state.face.node("local.own.approve"))
        XCTAssertNotNil(run?.state.face.node("local.own.answer"))
        XCTAssertNotNil(run?.state.face.node("local.own.reject"))
        XCTAssertTrue(key("return", isCommand: true))

        try await wait("the page") { self.model.openSheetID == "alerts" && self.run?.panel?.tree.node("local.own.page.words") != nil }
        XCTAssertNotNil(run?.panel?.tree.node("local.own.page.approve"))
        asked.cancel()
    }

    func testAnAlertWithAFormIsAnsweredOnItsOwnSheetPageWhoseMainButtonWaitsForARequiredField() async throws {
        try await openPanel()
        let asked = try await ask(["title=Note?", "from=CI", "form=field=note\ntitle=Note\nrequired=true\n", "approve=Push"], id: "note")
        try await selectAlerts(pages: 1)
        XCTAssertEqual(run?.state.face.shown(in: Style.Variant.card(SpotSize(columns: 4, rows: 2)), page: 0).contains("local.note.field.note"), false)
        XCTAssertNotNil(run?.state.face.node("local.note.answer"))
        XCTAssertFalse(model.hint.text.contains("Answer…"), model.hint.text)

        XCTAssertTrue(key("return", isCommand: true))
        try await wait("the sheet of the alert") { self.model.openSheetID == "alerts" && self.sheetPart("local.note.field.note") != nil }
        XCTAssertEqual(run?.sheetState.title, "Alerts")
        XCTAssertEqual(run?.sheetState.subtitle?.hasPrefix("CI · "), true)
        XCTAssertEqual(run?.panel?.tree.node("local.note.label.note")?.block.value("value"), "Note")
        XCTAssertEqual(sheetPart("local.note.page.approve")?.key, ActionKey(text: "cmd+return"))
        XCTAssertTrue(run?.panel?.tree.node("local.note.page.approve")?.block.value("class")?.contains("opacity-40") == true)
        model.setPart(try XCTUnwrap(sheetPart("local.note.field.note")), to: "Ship it")
        try await wait("the pause after typing") { self.clock.isSleeping(for: 0.3) }
        clock.advance(by: 0.3)
        try await wait("the kept value") { self.model.runs.cache.read("drafts", of: "alerts")?.value.contains("Ship it") == true }
        try await wait("the main button") { self.run?.panel?.tree.node("local.note.page.approve")?.block.value("class")?.contains("opacity-40") == false }
        model.pressPart(try XCTUnwrap(sheetPart("local.note.page.approve")))

        let answer = try await asked.value
        XCTAssertEqual(answer.code, 0, answer.errors)
        XCTAssertEqual(values(of: answer), ["button": ["approve"], "note": ["Ship it"]])
        try await wait("the sheet closes") { self.model.openSheetID == nil }
    }

    func testAnAddWithTheSameIdChangesTheAlertInPlaceAndEachCallerGetsTheAnswer() async throws {
        try await openPanel()
        let first = try await ask(push, id: "deploy")
        try await selectAlerts(pages: 1)

        let again = Task { try await self.alerts(["add", "title=Push now?", "reject=Stop", "approve=Push", "id=deploy"]) }

        try await wait("the new title") { self.run?.state.face.node("local.deploy.title")?.block.value("value") == "Push now?" }
        XCTAssertEqual(pages(), ["local.deploy"])
        XCTAssertTrue(key("return", isCommand: true))
        for caller in [first, again] {
            let approved = try await caller.value
            XCTAssertEqual(values(of: approved), ["button": ["approve"]])
        }
    }

    func testRemoveEndsTheWaitingCallAsClosedWithExitCode4() async throws {
        try await openPanel()
        let asked = try await ask(push, id: "push")

        let removed = try await alerts(["remove", "id=push"])

        XCTAssertEqual(removed.code, 0, removed.errors)
        let ended = try await asked.value
        XCTAssertEqual(ended.code, 4)
        XCTAssertEqual(ended.errors, "The alert push was closed.\n")
        let again = try await alerts(["remove", "id=push"])
        XCTAssertEqual(again.errors, "No alert waits with the id push.\n")
    }

    func testAnAskLeavesWhenOpenspotQuitsAndItsSenderAddsItAgainWhileATellStays() async throws {
        try await openPanel()
        let tell = try await tell(fyi)
        let asked = try await ask(push, id: "push")
        try await selectAlerts(pages: 2)

        relaunch()
        try await openPanel()

        try await selectAlerts(pages: 1)
        XCTAssertEqual(pages(), ["local.\(tell)"])
        let listed = try await alerts(["list"])
        XCTAssertEqual(values(of: listed)["id"], [tell])
        let again = try await ask(push, id: "push")
        try await selectAlerts(pages: 2)
        XCTAssertTrue(key("return", isCommand: true))
        let approved = try await again.value
        XCTAssertEqual(values(of: approved), ["button": ["approve"]])
        asked.cancel()
    }

    func testAnAskWhoseTimeRunsOutEndsItsCallWithExitCode5AtItsTimer() async throws {
        try await openPanel()
        let asked = Task { try await self.alerts(["add", "id=push"] + self.push) }
        try await wait("the timer") { !self.model.runs.timers(of: "alerts").isEmpty }
        let timer = try XCTUnwrap(model.runs.timers(of: "alerts").first)
        XCTAssertEqual(timer.action, "expire")

        let expired = try await alerts(["expire"] + timer.inputs.map { "\($0.name)=\($0.value)" })

        XCTAssertEqual(expired.code, 0, expired.errors)
        let ended = try await asked.value
        XCTAssertEqual(ended.code, 5)
        try await wait("the empty card") { self.placement() == nil }
    }

    func testAnAddThatCannotBeAnsweredOrDrawnFails() async throws {
        try await openPanel()
        let cases: [([String], String)] = [
            (["reject=Stop"], "An alert with reject needs approve too."),
            (["form=field=note\n"], "An alert with a form needs approve, or a button in its view, which sends the answer."),
            (["approve=Go", "view=button=go\n"], "A view holds its own buttons, such as a button=approve block, so leave out approve and reject."),
            (["timeout=2d"], "timeout takes a time of up to 24 hours, such as 90s, 10m or 2h: 2d"),
            (["icon=https://a.example/p.png"], "An alert from this Mac takes a picture from a file, not from the web."),
            (["view=picture=p\nvalue=https://a.example/p.png\n"], "An alert from this Mac takes a picture from a file, not from the web."),
            (["id=a b"], "An id takes 1 to 64 letters, digits, ., - or _: a b"),
        ]

        for (inputs, why) in cases {
            let sent = try await alerts(["add", "title=Push?"] + inputs)
            XCTAssertEqual(sent.code, 1, "\(inputs)")
            XCTAssertEqual(sent.errors, why + "\n", "\(inputs)")
        }
        let untitled = try await alerts(["add"])
        XCTAssertEqual(untitled.code, 2)
        let listed = try await alerts(["list"])
        XCTAssertEqual(values(of: listed)["id"] ?? [], [])
    }

    func testASpotThatBindsAlertsAddsAnAlertAndHearsItsAnswer() async throws {
        try """
        export default {
          async go(input, env) {
            const { id } = await env.alerts.add({ title: "Shipped", id: "shipped" })
            env.alerts.add({ title: "Ship?", approve: "Ship", id: "ship" })
            return { added: id }
          },
          async "alerts.answered"(input, env) {
            await env.cache.set("heard", [input.id, input.button || "", input.status, input.fields].join("|"))
          },
        }
        """.writeInline(to: spots.spotFile("deploy", extension: "js"), toml: "title = 'Deploy'\n[bindings]\nalerts = { spot = \"alerts\" }\n[on]\n\"alerts.answered\" = true\n[actions.go]\noutputs.added = 'text'\n")
        try await openPanel()

        let ran = try await model.runs.answer(of: try XCTUnwrap(run(of: "deploy")?.spot), "go", limit: 60)

        XCTAssertEqual(Frame(text: ran).outputs, [.init(key: "added", value: "shipped")], ran)
        try await selectAlerts(pages: 2)
        XCTAssertEqual(pages(), ["local.ship", "local.shipped"])
        XCTAssertTrue(key("return", isCommand: true))
        try await wait("the event") { self.model.runs.cache.read("heard", of: "deploy")?.value == "ship|approve|answered|" }
    }

    private func run(of id: String) -> SpotRun? {
        model.runsByID[id]
    }

    func testTheSheetWithNoAlertIsAGuideThatAddsAChannelOrCopiesACommand() async throws {
        try await openPanel()

        model.press("alerts")

        try await wait("the guide") { self.sheetPart("settings") != nil }
        XCTAssertEqual(run?.panel?.tree.node("guide.title")?.block.value("value"), "Let your programs ask you")
        XCTAssertEqual(run?.panel?.tree.node("guide.rows")?.children.count, 3)
        XCTAssertEqual(model.openItems?.shown.map(\.run) ?? [], [])
        XCTAssertEqual(sheetPart("settings")?.key, ActionKey(text: "cmd+return"))
        XCTAssertEqual(run?.panel?.tree.node("copy")?.block.value("data.command"), #"openspot spot run alerts add title="Done""#)
    }

    func testCopyClosesThePanelAndSaysCopied() async throws {
        try await openPanel(mac: Mac(clipboard: FakeClipboard()))
        model.press("alerts")
        try await wait("the guide") { self.sheetPart("copy") != nil }

        model.pressPart(try XCTUnwrap(sheetPart("copy")))

        try await wait("the toast") { self.model.toasts.queue.contains { $0.note.words == "Copied." } }
        try await wait("the panel closes") { self.host.dismissals == 1 }
    }

    func testTheSheetListsTheAsksThenTheTellsEachWithItsTime() async throws {
        try await openPanel()
        let id = try await tell(fyi + ["from=CI", "detail=412 tests"])
        let asked = try await ask(push, id: "push")
        try await selectAlerts(pages: 2)

        model.press("alerts")

        try await wait("the list") { self.model.openItems?.shown.count == 2 }
        XCTAssertEqual(run?.sheetState.subtitle, "2 waiting")
        XCTAssertEqual(model.openItems?.shown.map(\.run), ["local.push.entry", "local.\(id).entry"])
        XCTAssertEqual(listed("local.\(id).entry")?.subtitle, "CI · 412 tests")
        XCTAssertEqual(listed("local.push.entry")?.number?.text, "10 min left")
        XCTAssertEqual(listed("local.\(id).entry")?.number?.text, "just now")
        XCTAssertEqual(listed("local.push.entry")?.openTitle, "Answer…")
        asked.cancel()
    }

    func testTheSheetShowsTheButtonsOfTheSelectedAlertAtItsFootAndAnswersWithThem() async throws {
        try await openPanel()
        let id = try await tell(fyi)
        let asked = try await ask(push, id: "push")
        let noted = try await ask(["title=Note?", "form=field=note\ntitle=Note\n", "approve=Push"], id: "note")
        try await selectAlerts(pages: 3)

        model.press("alerts")

        try await wait("the foot of the first ask") { self.model.openParts?.parts.map(\.id) == ["local.push.entry.reject", "local.push.entry.approve"] }
        XCTAssertEqual(sheetPart("local.push.entry.approve")?.key, ActionKey(text: "cmd+return"))
        XCTAssertNil(sheetPart("local.push.entry.reject")?.key)
        XCTAssertTrue(key("down"))
        XCTAssertEqual(model.openParts?.parts.map(\.title), ["Answer…"])
        XCTAssertTrue(key("down"))
        XCTAssertEqual(model.openParts?.parts.map(\.id), ["local.\(id).entry.dismiss"])
        XCTAssertTrue(key("up"))
        XCTAssertTrue(key("up"))
        XCTAssertTrue(key("return", isCommand: true))

        let approved = try await asked.value
        XCTAssertEqual(values(of: approved), ["button": ["approve"]])
        noted.cancel()
    }

    private func pageShows(_ id: String) -> Bool {
        run?.panel?.tree.node("\(id).page.title") != nil && model.openItems?.shown.isEmpty != false
    }

    func testTheSheetOfOneAlertIsItsPageAndDismissClosesIt() async throws {
        try await openPanel()
        let id = "local.\(try await tell(fyi + ["from=CI", "detail=412 tests"]))"
        try await selectAlerts(pages: 1)

        XCTAssertTrue(key("return"))

        try await wait("the page") { self.model.openSheetID == "alerts" && self.pageShows(id) }
        XCTAssertEqual(run?.sheetState.title, "Alerts")
        XCTAssertEqual(run?.sheetState.subtitle?.hasPrefix("CI · "), true)
        XCTAssertEqual(run?.panel?.tree.node("\(id).page.detail")?.block.value("value"), "412 tests")
        XCTAssertEqual(model.openParts?.parts.last?.title, "Dismiss")
        XCTAssertTrue(key("return", isCommand: true))
        try await wait("the sheet closes") { self.model.openSheetID == nil }
        let listed = try await alerts(["list"])
        XCTAssertNil(values(of: listed)["id"])
    }

    func testTheLastDismissKeepsItsPageWhileTheSheetClosesAndItsCardIsGone() async throws {
        try await openPanel()
        let id = "local.\(try await tell(fyi))"
        try await selectAlerts(pages: 1)
        XCTAssertTrue(key("return"))
        try await wait("the page") { self.model.openSheetID == "alerts" && self.pageShows(id) }
        XCTAssertNil(run?.route)
        host.heldEnds = []

        XCTAssertTrue(key("return", isCommand: true))

        try await wait("the sheet closes") { self.model.openSheetID == nil }
        XCTAssertNotNil(model.closingSheet?.page.panel?.tree.node("\(id).page"))
        XCTAssertNil(placement())
        let ends = host.heldEnds ?? []
        host.heldEnds = nil
        ends.forEach { $0() }
    }

    func testTheGuideTakesNoRoomOnThePanel() async throws {
        try await openPanel()
        model.press("alerts")

        try await wait("the guide") { self.sheetPart("settings") != nil }

        XCTAssertNil(placement())
    }

    func testAlertsFromTheSearchWithOneAlertIsItsPage() async throws {
        try await openPanel()
        let id = "local.\(try await tell(fyi + ["from=CI"]))"
        try await selectAlerts(pages: 1)

        model.press("alerts")

        try await wait("the page") { self.model.openSheetID == "alerts" && self.pageShows(id) }
        XCTAssertNil(run?.route)
        XCTAssertEqual(run?.sheetState.subtitle, "CI · just now")
    }

    func testReturnOpensTheShownAlertOverTheListAndEachAnswerShowsTheNext() async throws {
        try await openPanel()
        let first = "local.\(try await tell(["title=One"]))"
        let second = "local.\(try await tell(["title=Two"]))"
        let third = "local.\(try await tell(["title=Three"]))"
        try await selectAlerts(pages: 3)
        XCTAssertTrue(key("right"))

        XCTAssertTrue(key("return"))
        try await wait("the second page") { self.run?.route == second && self.pageShows(second) }
        XCTAssertTrue(model.popPage())
        try await wait("the list") { self.model.openItems?.shown.map(\.run) == [first, second, third].map { "\($0).entry" } }
        XCTAssertNil(run?.panel?.tree.node("tells-head"))
        XCTAssertEqual(run?.sheetState.subtitle, "3 waiting")
        XCTAssertTrue(key("down"))
        XCTAssertTrue(key("return"))
        try await wait("the second page again") { self.run?.route == second && self.pageShows(second) }

        XCTAssertTrue(key("return", isCommand: true))
        try await wait("the third takes its place") { self.run?.route == third && self.pageShows(third) }
        XCTAssertTrue(key("return", isCommand: true))
        try await wait("the only one left is the first sheet") { self.run?.route == nil && self.pageShows(first) }
        XCTAssertTrue(key("return", isCommand: true))
        try await wait("the sheet closes") { self.model.openSheetID == nil }
    }

    func testAnAlertShowsANotificationWhileTheCardIsOffThePanel() async throws {
        try await openPanel()
        _ = try model.files.config.change { $0.arrangement.set(isOnPanel: false, of: "alerts") }
        await model.reload()

        _ = try await tell(fyi + ["from=CI"])

        try await wait("the notification") { self.model.toasts.queue.contains { $0.note.words == "Build passed" } }
        model.toasts.press(try XCTUnwrap(model.toasts.queue.last).id)
        try await wait("the sheet") { self.model.openSheetID == "alerts" }
    }

    func testTheTimelineKeepsEachAlertAndHowItEnded() async throws {
        try await openPanel()
        let asked = try await ask(push, id: "push")
        try await selectAlerts(pages: 1)
        XCTAssertTrue(key("return", isCommand: true))
        _ = try await asked.value

        try await wait("the entry of the answer") {
            self.model.runs.timeline.list(Timeline.Query(spots: ["alerts"]), at: self.clock.time)?.first?.detail == "From CI · You chose Push"
        }
    }
}
