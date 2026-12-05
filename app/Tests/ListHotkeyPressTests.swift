import XCTest
@testable import OpenspotCore

@MainActor
final class ListHotkeyPressTests: PanelCase {
    private var calls: URL { folder.appendingPathComponent("calls") }

    private func openList(hotkeys: Bool) async throws {
        let head = "button=forget\\ntitle=Forget\\nscope=item\\n\\n" + (hotkeys ? "box=list\\nrole=list\\nhotkeys=true\\n\\n" : "box=list\\nrole=list\\n\\n")
        let rows = (1...4).map { "item=r\($0)\\nparent=list\\ntitle=R\($0)\\n" }.joined(separator: "\\n")
        try script("list", toml: "title = 'List'\n\n[on]\n\"openspot.sheet.open\" = true", """
        case "$1" in
          press) sed -n 's/^input.openspot.item=//p' >> '\(calls.path)' ;;
          *) printf '\(head)\(rows)' ;;
        esac
        """)
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        model.press("list")
        try await wait("the open list") { self.model.openItems?.shown.count == 4 }
    }

    private func pressed() -> [String] {
        ((try? String(contentsOf: calls, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)
    }

    func testCommandThreePressesTheThirdRowAsReturnWould() async throws {
        try await openList(hotkeys: true)

        XCTAssertTrue(model.handleKey(ActionKey(name: "3", isCommand: true)))
        XCTAssertEqual(model.openItems?.selectedItem?.run, "r1")

        try await wait("the press of the third row") { self.pressed() == ["r3"] }
    }

    func testANumberPastTheLastRowPressesNothing() async throws {
        try await openList(hotkeys: true)

        XCTAssertFalse(model.handleKey(ActionKey(name: "5", isCommand: true)))
        model.runSelectedItem()

        try await wait("the press of Return") { self.pressed() == ["r1"] }
    }

    func testAListWithoutHotkeysPressesNothing() async throws {
        try await openList(hotkeys: false)

        XCTAssertFalse(model.handleKey(ActionKey(name: "3", isCommand: true)))
        model.runSelectedItem()

        try await wait("the press of Return") { self.pressed() == ["r1"] }
    }

    func testTheActionsMenuTakesTheNumberKeys() async throws {
        try await openList(hotkeys: true)
        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))
        XCTAssertNotNil(model.menu)

        _ = model.handleKey(ActionKey(name: "2", isCommand: true))
        model.closeMenu()
        model.runSelectedItem()

        try await wait("the press of Return") { self.pressed() == ["r1"] }
    }

    func testHoldingCommandShowsTheHotkeysAndTellsNoReaderOfTheList() async throws {
        try await openList(hotkeys: true)
        nonisolated(unsafe) var listTold = false
        withObservationTracking { _ = model.openItems } onChange: { listTold = true }

        model.hold(.command)
        XCTAssertTrue(model.showsHotkeys)
        model.hold([])

        XCTAssertFalse(model.showsHotkeys)
        XCTAssertFalse(listTold)
    }

    func testACommandKeyHidesTheHotkeysWhileCommandStaysDown() async throws {
        try await openList(hotkeys: true)
        model.hold(.command)

        _ = model.handleKey(ActionKey(name: "c", isCommand: true))

        XCTAssertFalse(model.showsHotkeys)
    }
}
