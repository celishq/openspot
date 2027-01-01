import XCTest
@testable import OpenspotCore

@MainActor
final class RowSelectionTests: PanelCase {
    private struct Cases: Decodable {
        struct Case: Decodable {
            let keys: [String]
            let selects: [String]
        }

        struct Act: Decodable {
            let selects: [String]
            let on: String?
            let leaves: [String]
        }

        let rows: [String]
        let cases: [Case]
        let acts: [Act]
    }

    private var calls: URL { folder.appendingPathComponent("calls") }

    private func cases() throws -> Cases {
        try JSONDecoder().decode(Cases.self, from: Data(contentsOf: Repo.root.appendingPathComponent("app/Tests/Vectors/selections.json")))
    }

    override func setUp() async throws {
        try await super.setUp()
        let rows = try cases().rows.map { "printf '\\nitem=\($0)\\nparent=list\\ntitle=\($0)\\ndata.name=\($0)\\n\($0 == "Delta" ? "hides=stop\\n" : "")'" }.joined(separator: "\n")
        try script("ads", toml: "title = 'Ads'\n[actions.bid]\ncode = 'BC'\nclose = false\ninputs.value = 'number'\n\n[actions.ask]\ncode = 'AS'\nclose = false\ninputs.why = 'text'\ninputs.days = 'number'\n\n[actions.fail]\ncode = 'F'\nclose = false\n\n\(TestSpot.sheet)", """
        input=$(cat)
        case "$1" in
          bid|stop) printf '%s\\n%s\\n' "$1" "$input" | grep -v '^setting' >> '\(calls.path)'; exit 0 ;;
          fail) exit 3 ;;
          ask) case "$input" in
            *input.why=*) printf '%s\\n%s\\n' "$1" "$input" >> '\(calls.path)'; exit 0 ;;
            *) printf 'form=ask\\ntitle=Ask\\n\\nfield=why\\ntitle=Why\\nvalue=x\\n'; exit 0 ;;
            esac ;;
        esac
        printf 'frame=\\n\\nbox=list\\nrole=list\\nselect=many\\n'
        \(rows)
        printf '\\nbutton=bid\\ntitle=Bid\\nscope=item\\n\\nbutton=stop\\ntitle=Stop\\nscope=item\\n\\nbutton=ask\\ntitle=Ask\\nscope=item\\n\\nbutton=fail\\ntitle=Fail\\nscope=item\\n'
        """)
        await model.reload()
    }

    private func open() async throws -> SpotRun {
        showPanel()
        model.press("ads")
        try await wait("the rows") { self.model.runsByID["ads"]?.list.shown.count == 4 && self.model.openSheetID == "ads" }
        return try XCTUnwrap(model.runsByID["ads"])
    }

    private func press(_ keys: [String]) {
        for key in keys {
            if key.hasPrefix("type:") { model.search(String(key.dropFirst("type:".count))) } else { _ = model.handlePanelKey(self.key(key)) }
        }
    }

    private func key(_ text: String) -> ActionKey {
        let parts = text.components(separatedBy: "+")
        return ActionKey(name: parts[parts.count - 1], isCommand: parts.contains("cmd"), isShift: parts.contains("shift"))
    }

    private func called() -> [String] {
        ((try? String(contentsOf: calls, encoding: .utf8)) ?? "").components(separatedBy: "\n").filter { !$0.isEmpty }
    }

    private var selected: [String]? {
        model.runsByID["ads"]?.list.picked?.items.map(\.run)
    }

    private func menu(typing text: String) {
        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "k", isCommand: true)))
        model.searchMenu(text)
    }

    func testTheKeysSelectWhatTheySelectInTheBrowser() async throws {
        let run = try await open()
        for each in try cases().cases {
            press(each.keys)
            XCTAssertEqual(Set(selected ?? []), Set(each.selects), "\(each.keys)")
            model.search("")
            run.list.clearPicked()
            run.list.selectFirst()
        }
        XCTAssertEqual(model.openSheetID, "ads")
    }

    func testOneActionGetsEverySelectedRowInOneCallAndClearsThem() async throws {
        _ = try await open()
        press(["shift+down", "shift+down"])
        menu(typing: "BC=75")
        XCTAssertEqual(model.menu?.head?.label, "3 selected")
        press(["return"])

        try await wait("the call") { self.called().count >= 5 }
        XCTAssertEqual(called().first, "bid")
        XCTAssertEqual(Set(called().dropFirst()), ["input.openspot.items=Alpha", "input.openspot.items=Beta", "input.openspot.items=Gamma", "input.value=75"])
        try await wait("no selection") { self.selected == [] }
    }

    func testAPickedActionAsksForItsNumberInTheMenu() async throws {
        _ = try await open()
        press(["shift+down"])
        menu(typing: "bid")
        press(["return"])
        XCTAssertEqual(model.menu?.prompt, "Bid")
        press(["backspace"])
        XCTAssertEqual(model.menu?.prompt, "Search actions")
        model.searchMenu("bid")
        press(["return"])
        model.searchMenu("x")
        press(["return"])
        press(["escape"])
        XCTAssertEqual(model.menu?.query, "")
        model.searchMenu("bid")
        press(["return"])
        model.searchMenu("75")
        press(["return"])

        XCTAssertNil(model.menu)
        try await wait("the call") { self.called().count >= 4 }
        XCTAssertEqual(called(), ["bid", "input.value=75", "input.openspot.items=Alpha", "input.openspot.items=Beta"])
    }

    func testTwoCodesRunInTurnOnEverySelectedRow() async throws {
        _ = try await open()
        press(["shift+down"])
        menu(typing: "BC=75 AS=2")
        press(["return"])

        try await wait("the form of the second") { self.model.form != nil }
        XCTAssertEqual(called(), ["bid", "input.value=75", "input.openspot.items=Alpha", "input.openspot.items=Beta"])
        model.submitForm()
        try await wait("the second call") { self.called().contains("ask") }
        XCTAssertEqual(called().filter { $0.hasPrefix("input.openspot.items=") }.count, 4)
    }

    func testACodeAfterAFormWaitsUntilItIsSaved() async throws {
        _ = try await open()
        menu(typing: "AS=2 BC=75")
        press(["return"])
        try await wait("the form") { self.model.form != nil }
        XCTAssertEqual(called(), [])

        model.submitForm()

        try await wait("both calls") { self.called().contains("bid") }
        XCTAssertEqual(called().first, "ask")
    }

    func testACodeAfterOneThatFailsDoesNotRun() async throws {
        let run = try await open()
        menu(typing: "F BC=75")
        press(["return"])

        try await wait("the failure") { run.failure != nil && !run.calls.contains { $0.handler == "fail" } }
        XCTAssertEqual(called(), [])
    }

    func testTheOnlyRowIsAListToo() async throws {
        _ = try await open()
        menu(typing: "bid 5")
        press(["return"])

        try await wait("the call") { self.called().count >= 5 }
        XCTAssertTrue(Set(called()).isSuperset(of: ["input.openspot.items=Alpha", "input.openspot.item=Alpha", "input.openspot.item.data.name=Alpha"]), "\(called())")
    }

    func testTheMenuOffersOnlyWhatEverySelectedRowDoes() async throws {
        _ = try await open()
        press(["cmd+a"])
        menu(typing: "")
        XCTAssertEqual(model.menu?.rows.map(\.title), ["Bid", "Ask", "Fail", "Settings"])
    }

    func testARightClickOnAnotherRowActsOnItAlone() async throws {
        let run = try await open()
        press(["shift+down"])
        let rows = run.list.shown
        XCTAssertEqual(run.list.acted(on: rows[3], isAlone: true).map(\.run), ["Delta"])
        XCTAssertEqual(run.list.acted(on: rows[1], isAlone: true).map(\.run), ["Alpha", "Beta"])
        XCTAssertEqual(run.list.acted(on: rows[3]).map(\.run), ["Alpha", "Beta"])
    }

    func testAFormKeepsTheSelectionUntilItIsSaved() async throws {
        _ = try await open()
        press(["shift+down"])
        menu(typing: "ask")
        press(["return"])
        try await wait("the form") { self.model.form != nil }
        XCTAssertEqual(selected, ["Alpha", "Beta"])

        model.submitForm()
        try await wait("the save") { self.called().filter { $0.hasPrefix("input.openspot.items=") }.count == 2 }
        try await wait("no selection") { self.selected == [] }
    }

    func testAnActionThatFailsKeepsTheSelection() async throws {
        let run = try await open()
        press(["shift+down"])
        menu(typing: "fail")
        press(["return"])
        try await wait("the failure") { run.failure != nil }
        XCTAssertEqual(selected, ["Alpha", "Beta"])
    }

    func testARowThatIsGoneIsSelectedNoMoreAndOneThatASearchHidesStays() {
        let rows = ["a", "b", "c"].map { SpotItem(title: $0, run: $0) }
        var list = ItemList(items: rows)
        list.take(ListShape(search: .local, perLine: 1, hotkeys: false, picksMany: true))
        list.pickAll()
        list.search("a")
        XCTAssertEqual(list.picked?.items.count, 3)

        list.replace(Array(rows.dropLast()))
        XCTAssertEqual(list.picked?.items.map(\.run), ["a", "b"])

        list.take(ListShape(search: .local, perLine: 1, hotkeys: false, picksMany: true, mayGoOn: true))
        list.replace([rows[0]])
        XCTAssertEqual(list.picked?.items.map(\.run), ["a", "b"])
    }

    func testAFloatSelectsByTheSameKeys() async throws {
        model.float("ads")
        try await wait("the rows") { self.model.runsByID["ads"]?.list.shown.count == 4 }
        for key in ["return", "shift+down"] { XCTAssertTrue(model.handleFloatKey(self.key(key), in: "ads")) }
        XCTAssertEqual(selected, ["Alpha", "Beta"])
        XCTAssertTrue(model.handleFloatKey(ActionKey(name: "escape"), in: "ads"))
        XCTAssertEqual(selected, [])
        XCTAssertTrue(model.runs.floating.contains("ads"))
    }

    func testAnActionLeavesSelectedWhatItLeavesInTheBrowser() async throws {
        let run = try await open()
        for (index, act) in try cases().acts.enumerated() {
            run.list.clearPicked()
            for item in run.list.shown where act.selects.contains(item.run) { run.list.turn(item) }
            let item = run.list.shown.first { $0.run == act.on ?? act.selects[0] }
            let entry = try XCTUnwrap(model.openEntry)
            model.openMenu(on: SpotsModel.Target(entry: entry, item: item, of: run, isAlone: act.on != nil))
            model.searchMenu("BC=75")
            press(["return"])

            try await wait("call \(index)") { self.called().filter { $0 == "bid" }.count == index + 1 }
            try await wait("what \(index) leaves") { self.selected == act.leaves }
        }
    }

    func testAGridTakesNoSelection() {
        let text = "frame=\n\nbox=list\nrole=list\nselect=many\nclass=grid grid-cols-3\n\nitem=a\nparent=list\ntitle=A\n"

        XCTAssertFalse(Frame(text: text).picksMany)
        XCTAssertTrue(FrameCheck(text: text).partFaults.contains { "\($0)".contains("is a grid") })
    }

    func testAnUnknownKindOfSelectionIsAFault() {
        let text = "frame=\n\nbox=list\nrole=list\nselect=all\n\nitem=a\nparent=list\ntitle=A\n"
        XCTAssertTrue(FrameCheck(text: text).partFaults.contains { "\($0)".contains("select=all") })
    }
}
