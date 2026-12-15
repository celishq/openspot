import XCTest
@testable import OpenspotCore

final class TriggerPanelTests: PanelCase {
    private func writeSnooze(answer: String = "") throws {
        try script("snooze", toml: "title = 'Snooze'\n[on]\ncommand = ['snooze', 'later']", """
        echo "$1" >> '\(folder.appendingPathComponent("calls").path)'
        case "$1" in
          show) printf 'item=a\\ntitle=A\\n\\nitem=b\\ntitle=B\\nclose=false\\n' ;;
          command|press) printf '\(answer)' ;;
        esac
        """)
    }

    private func going(_ name: String, shows view: String) throws -> URL {
        let calls = folder.appendingPathComponent("calls")
        try script(name, toml: "\(TestSpot.sheet)", """
        case "$1" in
          go) echo go >> '\(calls.path)' ;;
          *) printf '\(view)' ;;
        esac
        """)
        return calls
    }

    private func open() async {
        await model.reload()
        model.isShown = true
        model.panelWillShow()
    }

    private func type(_ query: String) {
        model.query = query
    }

    private func openSheet() async throws {
        await open()
        model.press("snooze")
        try await wait("the rows") { self.titles == ["A", "B"] && self.model.transition.phase == .open }
    }

    func testEachCommandWordIsASlashCommandOfTheSpot() async throws {
        try writeSnooze()
        await open()

        type("/later tomorrow")

        XCTAssertEqual(model.visible.map(\.state.title), ["later"])
        XCTAssertEqual(model.hint, "⏎ later \"tomorrow\"")
    }

    func testACommandThatReturnsNothingClosesThePanel() async throws {
        try writeSnooze()
        await open()

        type("/later")
        model.runSelected()

        try await wait("the close") { self.host.dismissals == 1 }
    }

    func testACommandThatReturnsAViewShowsItInItsSheet() async throws {
        try writeSnooze(answer: "frame=\\n\\ntext=done\\nvalue=Snoozed\\n")
        await open()

        type("/snooze tomorrow")
        model.runSelected()

        try await wait("the sheet") { self.model.openSheetID == "snooze" }
        XCTAssertEqual(host.dismissals, 0)
    }

    func testAPressThatReturnsNothingClosesThePanelUnlessTheItemSaysCloseFalse() async throws {
        try writeSnooze()
        try await openSheet()

        model.runSelectedItem()
        try await wait("the close") { self.host.dismissals == 1 }

        model.isShown = true
        model.panelWillShow()
        model.press("snooze")
        try await wait("the rows") { self.titles == ["A", "B"] }
        model.runsByID["snooze"]?.list.select(run: "b")
        model.runSelectedItem()
        try await pressEnded(2)
        XCTAssertEqual(host.dismissals, 1)
    }

    func testAPressThatReturnsAViewKeepsThePanel() async throws {
        try writeSnooze(answer: "frame=\\n\\ntext=done\\nvalue=Picked\\n")
        try await openSheet()

        model.runSelectedItem()

        try await pressEnded(1)
        XCTAssertEqual(host.dismissals, 0)
    }

    func testAButtonOfAListThatReturnsNothingClosesThePanelOnceItsCallEnds() async throws {
        let calls = try going("list", shows: "button=go\\ntitle=Go\\nscope=spot\\n\\nitem=a\\ntitle=Apple\\n")
        await open()
        model.press("list")
        try await wait("the open list") { self.model.openSheetID == "list" && self.model.openItems?.shown.count == 1 }
        let go = try XCTUnwrap(model.openEntry?.spot.frameActions.first { $0.id == "go" })

        model.run(go, on: SpotsModel.Target(entry: try XCTUnwrap(model.openEntry), item: nil))

        try await wait("the close") { self.host.dismissals == 1 }
        XCTAssertEqual(try String(contentsOf: calls, encoding: .utf8), "go\n")
    }

    func testAButtonOfAFrameThatReturnsNothingClosesThePanelOnceItsCallEnds() async throws {
        let calls = try going("frame", shows: "frame=\\nclass=gap-inner\\n\\ntext=words\\nvalue=Hello\\n\\nbutton=go\\ntitle=Go\\n")
        await open()
        model.pushFirst("frame", moving: true)
        try await wait("the button") { self.model.openParts?.parts.contains { $0.id == "go" } == true }

        model.pressPart(try XCTUnwrap(model.openParts?.parts.first { $0.id == "go" }))

        try await wait("the close") { self.host.dismissals == 1 }
        XCTAssertEqual(try String(contentsOf: calls, encoding: .utf8), "go\n")
    }

    func testAButtonOfAFrameWithConfirmRunsWhenItsToastLeaves() async throws {
        let calls = try going("frame", shows: "frame=\\nclass=gap-inner\\n\\ntext=words\\nvalue=Hello\\n\\nbutton=go\\ntitle=Go\\nconfirm=Going\\n")
        await open()
        model.pushFirst("frame", moving: true)
        try await wait("the button") { self.model.openParts?.parts.contains { $0.id == "go" } == true }

        model.pressPart(try XCTUnwrap(model.openParts?.parts.first { $0.id == "go" }))

        XCTAssertEqual(model.openParts?.parts.first { $0.id == "go" }?.label, "Go")
        XCTAssertEqual(model.runsByID["frame"]?.calls.contains { $0.handler == "go" }, false)
        XCTAssertEqual(host.dismissals, 0)
        let toast = try XCTUnwrap(model.toasts.queue.first { $0.note.fix == .wait })
        XCTAssertEqual(toast.note.words, "Going")

        model.toasts.dismiss(toast.id)

        try await wait("the close") { self.host.dismissals == 1 }
        XCTAssertEqual(try String(contentsOf: calls, encoding: .utf8), "go\n")
    }

    func testAButtonHandsItsActionTheValuesItHadAtThePress() async throws {
        let shown = folder.appendingPathComponent("shown")
        let calls = folder.appendingPathComponent("calls")
        let frame = { (path: String) in "frame=\nclass=gap-inner\n\nbutton=go\ntitle=Go\nconfirm=Going\ndata.path=\(path)\ndata.path=/b\n" }
        try frame("/a").write(to: shown, atomically: true, encoding: .utf8)
        try script("frame", toml: "title = 'Frame'\n[actions.go]", "if [ \"$1\" = go ]; then grep data > '\(calls.path)'; else cat '\(shown.path)'; fi")
        await open()
        model.pushFirst("frame", moving: true)
        try await wait("the button") { self.model.openParts?.parts.contains { $0.id == "go" } == true }
        model.pressPart(try XCTUnwrap(model.openParts?.parts.first { $0.id == "go" }))

        try frame("/late").write(to: shown, atomically: true, encoding: .utf8)
        model.runsByID["frame"]?.show(need: .change)
        try await wait("the new frame") { self.model.openParts?.tree.node("go")?.block.values("data.path").first == "/late" }
        model.toasts.dismiss(try XCTUnwrap(model.toasts.queue.first { $0.note.fix == .wait }).id)

        try await wait("the call") { (try? String(contentsOf: calls, encoding: .utf8))?.isEmpty == false }
        XCTAssertEqual(try String(contentsOf: calls, encoding: .utf8), "input.openspot.item.data.path=/a\ninput.openspot.item.data.path=/b\n")
    }

    func testAButtonOfTheActionsMenuHandsItsValuesAfterThoseOfTheItem() async throws {
        let calls = folder.appendingPathComponent("calls")
        try script("list", toml: "title = 'List'\n[actions.go]", "if [ \"$1\" = go ]; then grep data > '\(calls.path)'; else printf 'item=a\\ntitle=A\\ndata.path=/a\\n\\nbutton=go\\ntitle=Go\\nscope=item\\ndata.how=fast\\n'; fi")
        await open()
        model.press("list")
        try await wait("the row") { self.titles == ["A"] }
        let entry = try XCTUnwrap(model.openEntry)
        let go = try XCTUnwrap(entry.spot.frameActions.first { $0.id == "go" })

        model.run(go, on: SpotsModel.Target(entry: entry, item: model.openItems?.shown.first))

        try await wait("the call") { (try? String(contentsOf: calls, encoding: .utf8))?.isEmpty == false }
        XCTAssertEqual(try String(contentsOf: calls, encoding: .utf8), "input.openspot.item.data.path=/a\ninput.openspot.item.data.how=fast\n")
    }

    private func pressEnded(_ count: Int) async throws {
        let file = folder.appendingPathComponent("calls")
        try await wait("the end of the press") {
            let calls = ((try? String(contentsOf: file, encoding: .utf8)) ?? "").split(separator: "\n")
            return calls.filter { $0 == "press" }.count == count && self.model.runsByID["snooze"]?.calls.isEmpty == true
        }
    }
}
