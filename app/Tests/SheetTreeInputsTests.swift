import XCTest
@testable import OpenspotCore

final class SheetTreeInputsTests: PanelCase {
    private let form = """
    frame=\\nclass=gap-inner\\n\\nfield=name\\ntitle=Name\\nvalue=Ada\\n\\n\
    box=foot\\nclass=flex-row gap-inner\\n\\n\
    field=wifi
    type=bool\\nparent=foot\\ntitle=Wi-Fi\\nvalue=true\\n\\n\
    field=look
    type=choice\\nparent=foot\\nvalue=a\\n\\noption=a\\nparent=look\\ntitle=A\\n\\noption=b\\ntitle=B\\n\\n\
    field=level\\nparent=foot\\ntype=number\\nvariant=slider\\nvalue=50\\n\\n\
    field=key\\ntype=shortcut\\nvalue=option+c\\n\\n\
    button=save\\ntitle=Save\\nclose=false\\n\\n\
    box=card\\nparent=save\\n\\ntext=words\\nparent=card\\nvalue=Save now\\n\\n\
    number=battery\\nvalue=84\\nmax=100\\n
    """

    private let list = """
    frame=\\nclass=gap-inner\\n\\nfield=find\\nvariant=search\\n\\nbox=list\\nrole=list\\n\\n\
    item=a\\nparent=list\\ntitle=Apple\\nclose=false\\n\\nitem=b\\nparent=list\\ntitle=Banana\\n\\n\
    button=forget\\nparent=list\\ntitle=Forget\\nshortcut=cmd+f\\nclose=false\\n\\n\
    button=rename\\nparent=list\\ntitle=Rename\\n\\n\
    button=add\\ntitle=Add\\nclose=false\\n
    """

    private func open(_ sheet: String) async throws -> URL {
        let calls = folder.appendingPathComponent("calls")
        try script("tree", toml: "places = ['card']", "if [ \"$1\" = show ]; then printf '\(sheet)'; else v=$(sed -n -e 's/^input\\.openspot\\.item=//p' -e 's/^input\\.openspot\\.value=//p' | head -n 1); echo \"$1${v:+ $v}\" >> '\(calls.path)'; fi")
        await openPanel()
        model.pushFirst("tree", moving: true)
        try await wait("the open sheet") { self.model.openSheetID == "tree" }
        return calls
    }

    private func calls(in file: URL) -> [String] {
        ((try? String(contentsOf: file, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)
    }

    private func part(_ id: String) throws -> SpotPart {
        try XCTUnwrap(model.openParts?.parts.first { $0.id == id })
    }

    func testEachInputOfAWrittenTreeTakesTheKeysAndSendsItsValue() async throws {
        let calls = try await open(form)
        try await wait("the parts") { self.model.openParts != nil }

        XCTAssertEqual(model.openParts?.selectedPart?.id, "name")
        model.setPart(try part("name"), to: "Grace")
        try await wait("the text") { self.calls(in: calls).contains("name Grace") }

        XCTAssertTrue(model.handleKey(ActionKey(name: "down")))
        XCTAssertEqual(model.openParts?.selectedPart?.id, "wifi")
        XCTAssertTrue(model.handleKey(ActionKey(name: "return")))
        try await wait("the switch") { self.calls(in: calls).contains("wifi false") }

        XCTAssertTrue(model.handleKey(ActionKey(name: "right")))
        XCTAssertEqual(model.openParts?.selectedPart?.id, "look")
        XCTAssertTrue(model.handleKey(ActionKey(name: "return")))
        XCTAssertEqual(model.runsByID["tree"]?.menuOpening?.part, "look")
        model.setPart(try part("look"), to: "b")
        try await wait("the choice") { self.calls(in: calls).contains("look b") }

        XCTAssertTrue(model.handleKey(ActionKey(name: "right")))
        XCTAssertEqual(model.openParts?.selectedPart?.id, "level")
        XCTAssertTrue(model.handleKey(ActionKey(name: "right")))
        try await wait("the slider") { self.calls(in: calls).contains("level 55") }

        XCTAssertTrue(model.handleKey(ActionKey(name: "down")))
        XCTAssertEqual(model.openParts?.selectedPart?.id, "key")
        XCTAssertTrue(model.handleKey(ActionKey(name: "return")))
        XCTAssertEqual(model.recording, "key")
        model.stopRecording()

        XCTAssertTrue(model.handleKey(ActionKey(name: "down")))
        XCTAssertEqual(model.openParts?.selectedPart?.id, "save")
        XCTAssertTrue(model.handleKey(ActionKey(name: "return")))
        try await wait("the press of the button that holds a card") { self.calls(in: calls).contains("save") }
        XCTAssertEqual(model.openParts?.focusOrder.map(\.id), ["name", "wifi", "look", "level", "key", "save"])
    }

    func testTheItemsOfAWrittenTreeRunTakeTheirActionsAndLeaveForThePartsBelow() async throws {
        let calls = try await open(list)
        try await wait("the items") { self.titles == ["Apple", "Banana"] }

        XCTAssertNil(model.openParts?.selectedPart)
        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))
        XCTAssertEqual(model.menu?.rows.map(\.title).contains("Rename"), true)
        XCTAssertTrue(model.handleKey(escape))
        XCTAssertTrue(model.handleKey(ActionKey(name: "f", isCommand: true)))
        try await wait("the action on the item") { self.calls(in: calls).contains("forget a") }

        model.search("app")
        try await wait("the search") { self.titles == ["Apple"] }
        model.runSelectedItem()
        try await wait("the press of the item") { self.calls(in: calls).contains("press a") }
        model.search("")
        try await wait("all items") { self.titles == ["Apple", "Banana"] }

        for _ in 0..<2 where !model.handleKey(ActionKey(name: "down")) {
            XCTAssertTrue(model.handleSearchKey(ActionKey(name: "down")))
        }
        XCTAssertEqual(model.openParts?.selectedPart?.id, "add")
        XCTAssertTrue(model.handleKey(ActionKey(name: "return")))
        try await wait("the press of add") { self.calls(in: calls).contains("add") }
    }

    private let rowFoot = """
    frame=\\nclass=gap-inner\\n\\nbox=list\\nrole=list\\n\\n\
    item=a\\nparent=list\\ntitle=Apple\\nclose=false\\n\\n\
    button=a-keep\\nparent=a\\nclass=grow\\ntitle=Keep\\nclose=false\\n\\n\
    button=a-eat\\nparent=a\\nclass=grow bg-accent\\ntitle=Eat\\nshortcut=cmd+return\\nclose=false\\n\\n\
    item=b\\nparent=list\\ntitle=Banana\\nclose=false\\n\\n\
    button=b-peel\\nparent=b\\nclass=bg-accent\\ntitle=Peel\\nshortcut=cmd+return\\nclose=false\\n
    """

    func testTheFilledButtonsOfTheSelectedRowShowAtTheFootAndActOnIt() async throws {
        let calls = try await open(rowFoot)
        try await wait("the foot of Apple") { self.titles == ["Apple", "Banana"] && self.model.openParts?.parts.map(\.id) == ["a-keep", "a-eat"] }
        XCTAssertNil(model.openParts?.selectedPart)
        XCTAssertTrue(model.hint.text.hasPrefix("⌘⏎ Eat"), model.hint.text)

        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "return", isCommand: true)))
        try await wait("the press of Eat") { self.calls(in: calls).contains("a-eat") }

        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "down")))
        XCTAssertEqual(model.openItems?.selectedItem?.run, "b")
        XCTAssertEqual(model.openParts?.parts.map(\.id), ["b-peel"])
        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "down")))
        XCTAssertEqual(model.openParts?.selectedPart?.id, "b-peel")
        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "return")))
        try await wait("the press of Peel") { self.calls(in: calls).contains("b-peel") }

        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "up")))
        XCTAssertNil(model.openParts?.selectedPart)
        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "return")))
        try await wait("the press of Banana") { self.calls(in: calls).contains("press b") }
        XCTAssertFalse(self.calls(in: calls).contains("a-keep"))
    }

    func testPointingAtARowTakesTheSelectionFromAButtonButNotFromATextField() async throws {
        _ = try await open("frame=\\nclass=gap-inner\\n\\nfield=name\\ntitle=Name\\n\\nbox=list\\nrole=list\\n\\nitem=a\\nparent=list\\ntitle=Apple\\n\\nitem=b\\nparent=list\\ntitle=Banana\\n\\nbutton=add\\ntitle=Add\\nclose=false\\n")
        try await wait("the items") { self.titles == ["Apple", "Banana"] }
        let banana = try XCTUnwrap(model.openItems?.shown.last)

        model.focusPart(try part("name"))
        model.point(at: .item(banana, of: "tree", moved: true))
        XCTAssertEqual(model.openParts?.selectedPart?.id, "name")
        XCTAssertEqual(model.openItems?.selectedItem?.run, "a")

        model.focusPart(try part("add"))
        model.point(at: .item(banana, of: "tree", moved: true))
        XCTAssertNil(model.openParts?.selectedPart)
        XCTAssertEqual(model.openItems?.selectedItem?.run, "b")
    }

    func testARightOrForceClickOnAnItemOfASheetOpensItsMenuAndOffAnItemOpensNone() async throws {
        _ = try await open(list)
        try await wait("the items") { self.titles == ["Apple", "Banana"] }
        let banana = try XCTUnwrap(model.openItems?.shown.last)

        model.point(at: .item(banana, of: "tree", moved: false))
        model.openMenu(at: .zero)

        XCTAssertEqual(model.menuTarget?.item?.run, "b")
        XCTAssertEqual(model.menu?.rows.map(\.title).contains("Rename"), true)
        model.runItem(banana)
        XCTAssertNil(model.sheetClosing)
        XCTAssertEqual(model.openSheet?.calls.allSatisfy { $0.handler == ScriptEntry.show.name }, true)

        XCTAssertTrue(model.handleKey(escape))
        model.point(at: .item(nil, of: "tree", moved: false))
        model.openMenu(at: .zero)

        XCTAssertNil(model.menu)

        model.point(at: .item(banana, of: "tree", moved: false))
        XCTAssertTrue(model.handleKey(toPanel))
        try await wait("the panel") { self.model.openSheetID == nil }
        model.pushFirst("tree", moving: true)
        try await wait("the sheet again") { self.model.openSheetID == "tree" && self.titles == ["Apple", "Banana"] }
        model.openMenu(at: .zero)

        XCTAssertNil(model.menu)
        XCTAssertEqual(model.openItems?.selectedItem?.run, "a")
    }

    func testAnItemMenuOpensByKeyAndByClickEvenWithOnlyTheRowsOfTheFooter() async throws {
        _ = try await open("frame=\\nclass=gap-inner\\n\\nbox=list\\nrole=list\\n\\nitem=a\\nparent=list\\ntitle=Apple\\n\\nbutton=copy\\nparent=list\\ntitle=Copy\\nshortcut=cmd+return\\n")
        try await wait("the items") { self.titles == ["Apple"] }

        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))
        XCTAssertEqual(model.menuTarget?.item?.run, "a")

        XCTAssertTrue(model.handleKey(escape))
        model.point(at: .item(model.openItems?.shown.first, of: "tree", moved: false))
        model.openMenu(at: .zero)
        XCTAssertEqual(model.menuTarget?.item?.run, "a")
    }

    private let states = """
    frame=\\nclass=gap-inner\\n\\n\
    field=name\\ntitle=Name\\nclass=focus:bg-accent\\n\\n\
    field=mail\\ntitle=Mail\\nclass=bg-tile\\n\\n\
    button=save\\ntitle=Save\\nclose=false\\n\\n\
    text=words\\nparent=save\\nvalue=Save now\\nclass=selected:font-bold\\n
    """

    private let rows = """
    frame=\\nclass=gap-inner\\n\\nbox=list\\nrole=list\\nclass=focus:bg-tile\\n\\n\
    item=a\\nparent=list\\ntitle=Apple\\n\\nbutton=add\\ntitle=Add\\nclose=false\\n
    """

    private func node(_ id: String) throws -> ViewNode {
        try XCTUnwrap(model.openParts?.tree.node(id))
    }

    func testOnlyANodeThatNamesTheFocusOrHoldsOneThatDoesIsToldOfAMoveOfTheFocus() async throws {
        _ = try await open(states)
        try await wait("the parts") { self.model.openParts != nil }
        let tree = try XCTUnwrap(model.openParts?.tree)
        let selection = model.sheetContent(of: try XCTUnwrap(model.card(id: "tree"))).selectedPart
        let name = try node("name"), mail = try node("mail"), save = try node("save")

        XCTAssertTrue(tree.isSelected(name, selection: selection))
        XCTAssertFalse(tree.isSelected(mail, selection: selection))
        nonisolated(unsafe) var told: Set<String> = []
        for node in [name, mail, save] {
            withObservationTracking { _ = tree.isSelected(node, selection: selection) } onChange: { told.insert(node.id) }
        }
        XCTAssertTrue(model.handleKey(ActionKey(name: "down")))
        XCTAssertEqual(model.openParts?.selectedPart?.id, "mail")

        XCTAssertEqual(told, ["name", "save"])
        XCTAssertFalse(tree.isSelected(name, selection: selection))
        XCTAssertFalse(tree.isSelected(mail, selection: selection))
        XCTAssertTrue(model.handleKey(ActionKey(name: "down")))
        XCTAssertTrue(tree.isSelected(save, selection: selection))
        XCTAssertTrue(tree.follows([.pressed], at: save) == false && tree.follows([.selected], at: save))
    }

    func testTheRowsAreToldWhenTheFocusLeavesThemAndWhenItComesBack() async throws {
        _ = try await open(rows)
        try await wait("the items") { self.titles == ["Apple"] }
        let selection = model.sheetContent(of: try XCTUnwrap(model.card(id: "tree"))).selection
        nonisolated(unsafe) var told: [String] = []

        for (key, shown) in [("down", Int.max), ("up", 0)] {
            withObservationTracking { _ = selection() } onChange: { told.append(key) }
            XCTAssertTrue(model.handleKey(ActionKey(name: key)))
            XCTAssertEqual(selection(), shown)
        }

        XCTAssertEqual(told, ["down", "up"])
    }

    func testTheItemsHoldTheFocusUntilItLeavesThemForAPartBelow() async throws {
        _ = try await open(rows)
        try await wait("the items") { self.titles == ["Apple"] }
        let tree = try XCTUnwrap(model.openParts?.tree)
        let selection = model.sheetContent(of: try XCTUnwrap(model.card(id: "tree"))).selectedPart

        XCTAssertTrue(tree.isSelected(try node("list"), selection: selection))
        for _ in 0..<2 where !model.handleKey(ActionKey(name: "down")) {
            XCTAssertTrue(model.handleSearchKey(ActionKey(name: "down")))
        }
        XCTAssertEqual(model.openParts?.selectedPart?.id, "add")
        XCTAssertFalse(tree.isSelected(try node("list"), selection: selection))
    }

    func testTheFocusLinesOfASheetFollowTheMacsAppearanceAndAFloatShowsTheSheet() async throws {
        _ = try await open("frame=\\nclass=gap-inner\\n\\nbox=pair\\nclass=light:flex-row\\n\\nbutton=a\\nparent=pair\\ntitle=A\\n\\nbutton=b\\nparent=pair\\ntitle=B\\n")
        try await wait("the parts") { self.model.openParts != nil }

        XCTAssertEqual(model.openParts?.variants, [.sheet, .dark])
        model.runs.take(appearance: .light)
        XCTAssertEqual(model.openParts?.variants, [.sheet, .light])
        model.runs.take(appearance: .dark)
        model.float("tree")
        try await wait("the float") { self.model.runsByID["tree"]?.panel?.variants == [.sheet, .dark] }
    }
}
