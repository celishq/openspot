import XCTest
@testable import OpenspotCore

final class HandedKeysTests: PanelCase {
    private let lights = """
    frame=\\nclass=gap-inner\\n\\nbox=list\\nrole=list\\n\\n\
    item=lights\\nparent=list\\ntitle=Lights\\nclose=false\\n\\n\
    item=left\\nparent=list\\ntitle=Left\\nclose=false\\n\\n\
    item=auto\\nparent=list\\ntitle=Auto\\nclose=false\\n
    """

    private var calls: URL {
        folder.appendingPathComponent("calls")
    }

    private var selected: String? {
        model.openItems?.selectedItem?.title
    }

    private func openLights() async throws {
        try script("desk", toml: "places = ['card']", "if [ \"$1\" = show ]; then printf '\(lights)'; else v=$(sed -n 's/^input\\.openspot\\.item=//p' | head -n 1); echo \"$1 $v\" >> '\(calls.path)'; fi")
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        model.pushFirst("desk", moving: true)
        try await wait("the items") { self.titles == ["Lights", "Left", "Auto"] }
    }

    func testAnArrowThatThePanelIsHandedMovesTheSelectionOverASheetOfItems() async throws {
        try await openLights()

        XCTAssertNil(model.openParts)
        XCTAssertEqual(selected, "Lights")
        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "down")))
        XCTAssertEqual(selected, "Left")
        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "down")))
        XCTAssertEqual(selected, "Auto")
        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "up")))
        XCTAssertEqual(selected, "Left")
        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "up", isCommand: true)))
        XCTAssertEqual(selected, "Lights")
        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "up")))
        XCTAssertEqual(selected, "Auto")
    }

    func testReturnThatThePanelIsHandedPressesTheSelectedItemAndWithOptionIsLeftToTheText() async throws {
        try await openLights()
        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "down")))

        XCTAssertFalse(model.handlePanelKey(ActionKey(name: "return"), isPlain: false))
        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "return")))

        try await wait("the press of the item") { (try? String(contentsOf: self.calls, encoding: .utf8)) == "press left\n" }
    }

    func testThePanelLeavesToTheTextAKeyThatMovesNothing() async throws {
        try await openLights()

        XCTAssertFalse(model.handlePanelKey(ActionKey(name: "left")))
        XCTAssertFalse(model.handlePanelKey(ActionKey(name: "a")))
        XCTAssertEqual(selected, "Lights")
    }

    func testAnArrowOverThePanelMovesTheSelectionWhenThePanelIsHandedIt() async throws {
        try script("one", toml: "", "printf 'frame=\\n'")
        try script("two", toml: "", "printf 'frame=\\n'")
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        let first = model.selection.card

        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "right")))

        XCTAssertNotEqual(model.selection.card, first)
    }
}
