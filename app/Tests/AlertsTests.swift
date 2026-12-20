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

    private func send(_ inputs: [String]) async throws -> String {
        let sent = try await alerts(["send"] + inputs)
        XCTAssertEqual(sent.code, 0, sent.errors)
        return try XCTUnwrap(values(of: sent)["id"]?.first, sent.output)
    }

    private func values(of answer: CommandAnswer) -> [String: [String]] {
        Dictionary(grouping: Frame(text: answer.output).outputs, by: \.key).mapValues { $0.map(\.value) }
    }

    private func answer(_ id: String) async throws -> CommandAnswer {
        try await alerts(["answer", "id=\(id)"])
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

    private func answered(_ id: String, _ expected: [String: [String]]) async throws {
        var last = CommandAnswer()
        try await wait("the answer \(expected), got \(last.output)\(last.errors)", asking: {
            last = try await self.answer(id)
            return last.code == 0 && self.values(of: last) == expected
        })
    }

    func testASendPutsTheCardFirstOnThePanelAndItTakesNoRoomUntilThen() async throws {
        try await openPanel()
        XCTAssertNil(placement())
        XCTAssertEqual(model.cards.first { $0.isOnPanel }?.id, "alerts")

        let id = try await send(push)

        try await wait("the card") { self.placement()?.size == SpotSize(columns: 4, rows: 2) }
        XCTAssertEqual(placement()?.row, 0)
        XCTAssertEqual(pages(), ["local.\(id)"])
    }

    func testAnswerFailsWhileTheAlertWaitsThenPrintsTheButtonThatReturnOrBackspacePressed() async throws {
        try await openPanel()
        let first = try await send(push)
        try await selectAlerts(pages: 1)

        let waits = try await answer(first)
        XCTAssertEqual(waits.code, 1)
        XCTAssertEqual(waits.errors, "The alert \(first) still waits for an answer.\n")
        XCTAssertTrue(model.hint.hasPrefix("⏎ Push   ⌫ Stop"), model.hint)
        XCTAssertEqual(model.hintLead, ["10m left · from CI"])
        XCTAssertTrue(key("return"))
        try await answered(first, ["button": ["approve"]])

        let second = try await send(push)
        try await selectAlerts(pages: 1)
        XCTAssertTrue(key("backspace"))
        try await answered(second, ["button": ["reject"]])
    }

    func testAnAlertThatOnlyTellsIsDismissedWithBackspaceAndAnswersClosed() async throws {
        try await openPanel()
        let id = try await send(fyi)
        try await selectAlerts(pages: 1)

        XCTAssertTrue(model.hint.hasPrefix("⌫ Dismiss"), model.hint)
        XCTAssertEqual(model.hintLead, [])
        XCTAssertTrue(key("backspace"))

        try await answered(id, ["status": ["closed"]])
        try await wait("the empty card") { self.placement() == nil }
    }

    func testAnAskComesBeforeATellAndListGivesTheirIdsInThatOrder() async throws {
        try await openPanel()
        let tell = try await send(fyi)
        let ask = try await send(push)

        try await selectAlerts(pages: 2)

        XCTAssertEqual(pages(), ["local.\(ask)", "local.\(tell)"])
        let listed = try await alerts(["list"])
        XCTAssertEqual(values(of: listed)["id"], [ask, tell])
    }

    func testAnOwnViewIsTheWholePageAndItsButtonsTakeTheirKeys() async throws {
        try await openPanel()
        let id = try await send(["title=Push?", "view=text=words\nvalue=412 tests\n\nbutton=reject\ntitle=Stop\n\nbutton=approve\ntitle=Push\n"])
        try await selectAlerts(pages: 1)

        XCTAssertNotNil(run?.state.face.node("local.\(id).words"))
        XCTAssertNil(run?.state.face.node("local.\(id).title"))
        XCTAssertTrue(model.hint.hasPrefix("⏎ Push   ⌫ Stop"), model.hint)
        XCTAssertTrue(key("backspace"))

        try await answered(id, ["button": ["reject"]])
    }

    func testAButtonOfAnAlertWithAFormOpensTheFormAndSaveAnswersWithItsFields() async throws {
        try await openPanel()
        let id = try await send(["title=Note?", "form=field=note\ntitle=Note\n", "approve=Push"])
        try await selectAlerts(pages: 1)

        XCTAssertTrue(key("return"))
        try await wait("the form") { self.model.form?.draft.form.title == "Note?" }
        model.setFormValue("Ship it", for: "note")
        model.submitForm()

        try await answered(id, ["button": ["approve"], "note": ["Ship it"]])
    }

    func testASendWithTheSameIdChangesTheAlertInPlaceAndItStillWaits() async throws {
        try await openPanel()
        _ = try await send(push + ["id=deploy"])
        try await selectAlerts(pages: 1)

        let again = try await send(["title=Push now?", "reject=Stop", "approve=Push", "id=deploy"])

        XCTAssertEqual(again, "deploy")
        try await wait("the new title") { self.run?.state.face.node("local.deploy.title")?.block.value("value") == "Push now?" }
        XCTAssertEqual(pages(), ["local.deploy"])
        let waits = try await answer("deploy")
        XCTAssertEqual(waits.code, 1)
        XCTAssertTrue(key("return"))
        try await answered("deploy", ["button": ["approve"]])
    }

    func testCloseEndsAnAlertAsClosedAndAnUnknownIdAnswersClosed() async throws {
        try await openPanel()
        let id = try await send(push)

        let closed = try await alerts(["close", "id=\(id)"])

        XCTAssertEqual(closed.code, 0, closed.errors)
        try await answered(id, ["status": ["closed"]])
        try await answered("never-sent", ["status": ["closed"]])
        let again = try await alerts(["close", "id=\(id)"])
        XCTAssertEqual(again.errors, "No alert waits with the id \(id).\n")
    }

    func testAnAlertWhoseTimeRanOutEndsAsTimeoutAndLeavesTheCard() async throws {
        try await openPanel()
        let id = try await send(push)
        try await selectAlerts(pages: 1)
        let kept = try XCTUnwrap(model.runs.cache.read("alerts", of: "alerts")?.value)
        var alerts = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(kept.utf8)) as? [[String: Any]])
        alerts[0]["due"] = 0
        try model.runs.cache.keep(String(decoding: try JSONSerialization.data(withJSONObject: alerts), as: UTF8.self), as: "alerts", of: "alerts")

        try await answered(id, ["status": ["timeout"]])

        try await wait("the empty card") { self.placement() == nil }
    }

    func testASendThatCannotBeAnsweredOrDrawnFails() async throws {
        try await openPanel()
        let cases: [([String], String)] = [
            (["reject=Stop"], "An alert with reject needs approve too."),
            (["form=field=note\n"], "An alert with a form needs approve, or a button in its view, which sends the answer."),
            (["approve=Go", "view=button=go\n"], "A view holds its own buttons, such as a button=approve block, so leave out approve and reject."),
            (["timeout=2d"], "timeout takes a time of up to 24 hours, such as 90s, 10m or 2h: 2d"),
            (["id=a b"], "An id takes 1 to 64 letters, digits, ., - or _: a b"),
        ]

        for (inputs, why) in cases {
            let sent = try await alerts(["send", "title=Push?"] + inputs)
            XCTAssertEqual(sent.code, 1, "\(inputs)")
            XCTAssertEqual(sent.errors, why + "\n", "\(inputs)")
        }
        let untitled = try await alerts(["send"])
        XCTAssertEqual(untitled.code, 2)
        let listed = try await alerts(["list"])
        XCTAssertEqual(values(of: listed)["id"] ?? [], [])
    }

    func testASpotThatBindsAlertsSendsAnAlert() async throws {
        try """
        export default {
          async go(input, env) {
            return { sent: (await env.alerts.send({ title: "Ship?", approve: "Ship", id: "ship" })).id }
          },
        }
        """.writeInline(to: spots.spotFile("deploy", extension: "js"), toml: "title = 'Deploy'\n[bindings]\nalerts = { spot = \"alerts\" }\n[actions.go]\noutputs.sent = 'text'\n")
        try await openPanel()

        let ran = try await model.runs.answer(of: try XCTUnwrap(run(of: "deploy")?.spot), "go", limit: 60)

        XCTAssertEqual(Frame(text: ran).outputs, [.init(key: "sent", value: "ship")], ran)
        try await selectAlerts(pages: 1)
        XCTAssertEqual(pages(), ["local.ship"])
    }

    private func run(of id: String) -> SpotRun? {
        model.runsByID[id]
    }

    func testTheSheetWithNoAlertSaysHowToSendOne() async throws {
        try await openPanel()

        model.press("alerts")

        try await wait("the empty page") { self.run?.panel?.tree.node("title")?.block.value("value") == "Nothing waiting" }
        let tree = try XCTUnwrap(run?.panel?.tree)
        XCTAssertNil(run?.sheetState.subtitle)
        XCTAssertEqual(tree.node("facts")?.children.count, 3)
        XCTAssertNotNil(tree.node("settings"))
    }

    func testAnAlertShowsANotificationWhileTheCardIsOffThePanel() async throws {
        try await openPanel()
        _ = try model.files.config.change { $0.arrangement.set(isOnPanel: false, of: "alerts") }
        await model.reload()

        _ = try await send(fyi + ["from=CI"])

        try await wait("the notification") { self.model.toasts.queue.contains { $0.note.words == "Build passed" } }
        model.toasts.press(try XCTUnwrap(model.toasts.queue.last).id)
        try await wait("the sheet") { self.model.openSheetID == "alerts" }
    }

    func testTheTimelineKeepsEachAlertAndHowItEnded() async throws {
        try await openPanel()
        let id = try await send(push)
        try await selectAlerts(pages: 1)
        XCTAssertTrue(key("return"))
        try await answered(id, ["button": ["approve"]])

        try await wait("the entry of the answer") {
            self.model.runs.timeline.list(Timeline.Query(spots: ["alerts"]), at: self.clock.time)?.first?.detail == "From CI · You chose Push"
        }
    }
}
