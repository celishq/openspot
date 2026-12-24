import XCTest
@testable import OpenspotCore

@MainActor
final class PanelCloseTests: PanelCase {
    private let clock = FakeClock()

    override var runClock: RunClock { clock.value }

    private func open(_ rows: String, answer: String, toml: String = "title = 'List'\n[actions.go]") async throws {
        try script("list", toml: toml, """
        case "$1" in
          show) printf '\(rows)' ;;
          *) \(answer) ;;
        esac
        """)
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        model.pushFirst("list", moving: true)
        try await wait("the open list") { self.model.openSheetID == "list" && (self.model.openItems?.shown.isEmpty == false || self.model.openParts?.parts.isEmpty == false) }
    }

    private func go() throws {
        let entry = try XCTUnwrap(model.openEntry)
        let go = try XCTUnwrap(entry.spot.frameActions.first { $0.id == "go" })
        model.run(go, on: SpotsModel.Target(entry: entry, item: model.openItems?.shown.first))
    }

    private var failures: [String] { host.notes.filter { $0.contains("needs the panel") } }

    private let rows = #"button=go\ntitle=Go\nwait=Getting it\n\nitem=a\ntitle=A\n"#
    private let form = #"printf 'form=go\ntitle=Name\n\nfield=name\ntitle=Name\n'"#

    func testAFormOfAButtonThatClosesFailsInAToastAndThePanelStaysClosed() async throws {
        try await open(rows, answer: form)

        try go()

        XCTAssertEqual(host.dismissals, 1)
        try await wait("the failure") { self.failures.count == 1 }
        XCTAssertTrue(failures[0].hasSuffix("Its form needs the panel, which this action closes. Add `close = false` to the action."), failures[0])
        XCTAssertNil(model.form)
        XCTAssertEqual(host.shows, 0)
    }

    func testAFormOfARowThatClosesFailsInAToast() async throws {
        try await open(rows, answer: form)

        model.runItem(try XCTUnwrap(model.openItems?.shown.first))

        XCTAssertEqual(host.dismissals, 1)
        try await wait("the failure") { self.failures.count == 1 }
        XCTAssertNil(model.form)
        XCTAssertEqual(host.shows, 0)
    }

    func testAFormOfASheetButtonThatClosesFailsInAToast() async throws {
        try await open(#"frame=\nclass=gap-inner\n\ntext=words\nvalue=Hello\n\nbutton=go\ntitle=Go\n"#, answer: form, toml: "title = 'List'\n\(TestSpot.sheet)")

        model.pressPart(try XCTUnwrap(model.openParts?.parts.first { $0.id == "go" }))

        XCTAssertEqual(host.dismissals, 1)
        try await wait("the failure") { self.failures.count == 1 }
        XCTAssertEqual(host.shows, 0)
    }

    func testAFormOfTheMainCommandPressedOnThePanelFailsInAToastAndOneOfItsKeyOpensThePanel() async throws {
        try script("note", toml: "title = 'Note'\n[actions.add]\ntitle = 'Add'", form)
        await model.reload()
        model.isShown = true
        model.panelWillShow()

        model.run(try XCTUnwrap(model.entry("note")))

        try await wait("the failure") { self.failures.count == 1 }
        XCTAssertEqual(host.shows, 0)

        model.press(GlobalKey(spot: "note", act: .command("add"), trigger: .key(try XCTUnwrap(Shortcut(text: "ctrl+option+d")))))
        try await wait("the form of the key") { self.model.form != nil }
        XCTAssertEqual(failures.count, 1)
    }

    func testAPageOfAButtonThatClosesFailsInAToast() async throws {
        let gate = folder.appendingPathComponent("gate").path
        try await open(rows, answer: "while [ ! -e '\(gate)' ]; do sleep 0.02; done")
        try go()
        let run = try XCTUnwrap(model.runsByID["list"])
        let made = try XCTUnwrap(run.calls.first { $0.handler == "go" })
        let call = OpenCall(SpotRun.Call(message: Message("go"), key: "go", purpose: .act(SpotRun.Act(press: Press(after: .close)))), started: made.started)

        run.take(.route(.push(spot: nil, route: "a", title: nil, replace: false)), of: call)
        FileManager.default.createFile(atPath: gate, contents: nil)

        XCTAssertTrue(call.refusal?.reason.hasPrefix("Its page needs the panel") == true)
        XCTAssertEqual(host.shows, 0)
        XCTAssertNil(run.route)
    }

    func testASlowActSaysItsWaitInAToastUntilItEnds() async throws {
        let gate = folder.appendingPathComponent("gate").path
        try await open(rows, answer: "while [ ! -e '\(gate)' ]; do sleep 0.02; done")
        try go()
        try await wait("the pause") { self.clock.isSleeping(for: 3) }
        XCTAssertTrue(model.toasts.queue.isEmpty)

        clock.advance(by: 3)

        try await wait("the wait toast") { self.model.toasts.queue.map(\.note.words) == ["Getting it…"] }
        XCTAssertEqual(model.toasts.queue.first?.note.kind, .work)
        FileManager.default.createFile(atPath: gate, contents: nil)
        try await wait("no toast") { self.model.toasts.queue.isEmpty }
    }

    func testTheWaitToastLeavesWithItsSpot() async throws {
        let gate = folder.appendingPathComponent("gate").path
        let started = folder.appendingPathComponent("started").path
        try await open(rows, answer: "touch '\(started)'; while [ ! -e '\(gate)' ]; do sleep 0.02; done")
        try go()
        try await wait("the pause") { self.clock.isSleeping(for: 3) }
        clock.advance(by: 3)
        try await wait("the wait toast") { self.model.toasts.queue.map(\.note.words) == ["Getting it…"] }
        try await wait("the script") { FileManager.default.fileExists(atPath: started) }

        try FileManager.default.removeItem(at: spots.appendingPathComponent("list.spot"))
        await model.reload()

        try await wait("no toast") { self.model.toasts.queue.isEmpty }
        FileManager.default.createFile(atPath: gate, contents: nil)
    }

    func testRowsHeldByAPressShowWhenThePanelComesBackBeforeItHasHidden() async throws {
        try await open(rows, answer: #"printf 'item=b\ntitle=B\n'"#)
        let run = try XCTUnwrap(model.runsByID["list"])
        model.runs.panelOpened()
        model.runs.isPanelClosing = true
        run.pick(try XCTUnwrap(run.list.shown.first), as: Press(after: .close))
        try await wait("the end") { run.calls.isEmpty }

        model.runs.panelOpened()

        try await wait("the new rows") { run.list.all.map(\.run) == ["b"] }
    }

    func testAQuickActShowsNoWaitToast() async throws {
        try await open(rows, answer: ":")
        try go()
        try await wait("the end") { self.model.runsByID["list"]?.calls.isEmpty == true }
        try await wait("no pause") { !self.clock.isSleeping(for: 3) }

        XCTAssertTrue(model.toasts.queue.isEmpty)
    }

    func testRowsOfAPressWaitUntilThePanelHasClosed() async throws {
        try await open(rows, answer: #"printf 'item=b\ntitle=B\n'"#)
        let run = try XCTUnwrap(model.runsByID["list"])
        model.runs.panelOpened()

        model.runs.isPanelClosing = true
        run.pick(try XCTUnwrap(run.list.shown.first), as: Press(after: .close))
        try await wait("the end") { run.calls.isEmpty }
        XCTAssertEqual(run.list.all.map(\.run), ["a"])

        model.runs.isPanelClosing = false
        try await wait("the new rows") { run.list.all.map(\.run) == ["b"] }
    }

    func testARowThatPushesAPageKeepsThePanel() async throws {
        try await open(#"item=a\ntitle=A\naction=spot push list more\n"#, answer: ":")

        model.runItem(try XCTUnwrap(model.openItems?.shown.first))

        XCTAssertEqual(host.dismissals, 0)
    }

    private func slowSpot(_ toml: String) throws -> String {
        let gate = folder.appendingPathComponent("gate").path
        try script("slow", toml: toml, "[ \"$1\" = show ] || while [ ! -e '\(gate)' ]; do sleep 0.02; done")
        return gate
    }

    private func expectWaitToast(until gate: String) async throws {
        try await wait("the pause") { self.clock.isSleeping(for: 3) }
        clock.advance(by: 3)
        try await wait("the wait toast") { self.model.toasts.queue.map(\.note.words) == ["Getting it…"] }
        FileManager.default.createFile(atPath: gate, contents: nil)
        try await wait("no toast") { self.model.toasts.queue.isEmpty }
    }

    func testASlowMainCommandSaysItsWaitInAToast() async throws {
        let gate = try slowSpot("title = 'Slow'\n[actions.get]\ntitle = 'Get'\nwait = 'Getting it'")
        await model.reload()
        model.isShown = true
        model.panelWillShow()

        model.run(try XCTUnwrap(model.entry("slow")))

        XCTAssertEqual(host.dismissals, 1)
        try await expectWaitToast(until: gate)
    }

    private let taking = "title = 'Taker'\n[actions.get]\ntitle = 'Get'\ntakes = ['text']\nwait = 'Getting it'\ninputs.text = { type = 'text', required = true }"

    private func offer() throws -> TakingAction {
        try XCTUnwrap(model.entry("taker")?.spot.takingActions.first)
    }

    func testAFormOfAnActionOnAnAttachmentFailsInAToast() async throws {
        try script("taker", toml: taking, form)
        await model.reload()
        model.isShown = true
        model.panelWillShow()

        model.give(Thing(.text("words")), to: "taker", by: try offer()) { _ in }

        XCTAssertEqual(host.dismissals, 1)
        try await wait("the failure") { self.failures.count == 1 }
        XCTAssertEqual(host.shows, 0)
    }

    func testAFormOfAnActionThatAnotherSpotOffersFailsInAToast() async throws {
        try script("taker", toml: "title = 'Taker'\n[actions.get]", form)
        try script("other", toml: "title = 'Other'", "echo")
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        let target = SpotsModel.Target(entry: try XCTUnwrap(model.entry("other")), item: nil)
        let action = CommandAction(id: "get", title: "Get", after: .close)

        model.start(action, offeredBy: "taker", on: target)

        XCTAssertEqual(host.dismissals, 1)
        try await wait("the failure") { self.failures.count == 1 }
        XCTAssertEqual(host.shows, 0)
    }

    func testAFormOfAShortcutRecordedInARowFailsInAToast() async throws {
        try await open(rows, answer: form)
        let run = try XCTUnwrap(model.runsByID["list"])
        let row = try XCTUnwrap(run.list.shown.first)

        model.close(on: Press(after: row.after, wait: row.wait)) { run.set(row, to: "cmd+d", as: Press(after: row.after)) }

        XCTAssertEqual(host.dismissals, 1)
        try await wait("the failure") { self.failures.count == 1 }
        XCTAssertEqual(host.shows, 0)
    }

    func testAnActionThatOpensAPageKeepsThePanel() throws {
        let page = try XCTUnwrap(PeekAct(block: TextBlock(fields: [.init(key: "action", value: "spot push list more")])))
        let copy = try XCTUnwrap(PeekAct(block: TextBlock(fields: [.init(key: "action", value: "clipboard copy --text a")])))

        XCTAssertEqual(CommandAction.act(page, name: "page", title: "Page").after, .stay)
        XCTAssertEqual(CommandAction.act(copy, name: "copy", title: "Copy").after, .close)
    }
}
