import XCTest
@testable import OpenspotCore

final class SwitchSheetKeysTests: PanelCase {
    private let switches = """
    frame=\\nactive=true\\nrecents=false\\nvalue=lights\\n\\n\
    switch=lights\\ntitle=Lights\\nvalue=true\\n\\n\
    switch=left\\ntitle=Left\\nvalue=true\\n\\n\
    switch=auto\\ntitle=Auto\\nvalue=false\\n
    """

    private var calls: URL {
        folder.appendingPathComponent("calls")
    }

    private var selected: String? {
        model.openItems?.selectedItem?.title
    }

    private func openSwitches() async throws {
        try script("desk", toml: "places = ['grid', 'window']", "if [ \"$1\" = show ]; then printf '\(switches)'; else echo \"$1\" >> '\(calls.path)'; fi")
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        model.pushFirst("desk", moving: true)
        try await wait("the switches") { self.titles == ["Lights", "Left", "Auto"] }
    }

    func testAnArrowThatThePanelIsHandedMovesTheSelectionOverASheetOfSwitches() async throws {
        try await openSwitches()

        XCTAssertNil(model.openParts)
        XCTAssertEqual(selected, "Lights")
        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "down")))
        XCTAssertEqual(selected, "Left")
        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "down")))
        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "down")))
        XCTAssertEqual(selected, "Auto")
        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "up")))
        XCTAssertEqual(selected, "Left")
        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "up", isCommand: true)))
        XCTAssertEqual(selected, "Lights")
        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "up")))
        XCTAssertEqual(selected, "Lights")
    }

    func testReturnThatThePanelIsHandedFlipsTheSelectedSwitchAndWithOptionIsLeftToTheText() async throws {
        try await openSwitches()
        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "down")))

        XCTAssertFalse(model.handlePanelKey(ActionKey(name: "return"), isPlain: false))
        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "return")))

        try await wait("the run of the switch") { (try? String(contentsOf: self.calls, encoding: .utf8)) == "left\n" }
    }

    func testThePanelLeavesToTheTextAKeyThatMovesNothing() async throws {
        try await openSwitches()

        XCTAssertFalse(model.handlePanelKey(ActionKey(name: "left")))
        XCTAssertFalse(model.handlePanelKey(ActionKey(name: "a")))
        XCTAssertEqual(selected, "Lights")
    }

    func testAnArrowOverTheGridMovesTheSelectionWhenThePanelIsHandedIt() async throws {
        try script("one", toml: "", "printf 'frame=\\n'")
        try script("two", toml: "", "printf 'frame=\\n'")
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        let first = model.selected

        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "right")))

        XCTAssertNotEqual(model.selected, first)
    }
}
