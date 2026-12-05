import XCTest
@testable import OpenspotCore

@MainActor
final class SelectedBlockPressTests: PanelCase {
    private var calls: URL { folder.appendingPathComponent("calls") }

    private func open(_ frame: String) async throws {
        try script("blocks", toml: "title = 'Blocks'\n\n[on]\n\"openspot.sheet.open\" = true", """
        case "$1" in
          press) sed -n 's/^input.openspot.item\\(.*\\)=/\\1 /p' | sed 's/^ //' >> '\(calls.path)' ;;
          display) sed -n 's/^input.openspot.value=/display /p' >> '\(calls.path)' ;;
          *) printf '\(frame)' ;;
        esac
        """)
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        model.press("blocks")
        try await wait("the open sheet") { self.model.openSheet?.panel != nil || self.model.openItems?.shown.isEmpty == false }
    }

    private func pressed() -> [String] {
        ((try? String(contentsOf: calls, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)
    }

    func testReturnOnASelectedNumberOfAListPressesItsID() async throws {
        try await open("text=head\\nvalue=Usage\\n\\nnumber=cpu\\ntitle=CPU\\nvalue=40\\nselectable=true\\ndata.core=all\\n")
        XCTAssertEqual(model.openItems?.selectedItem?.run, "cpu")

        model.runSelectedItem()

        try await wait("the press of the number") { self.pressed() == ["cpu", ".data.core all"] }
    }

    func testThePointerRunsNoRowThatCannotBeSelected() async throws {
        try await open("text=head\\nvalue=Usage\\n\\nitem=a\\ntitle=A\\n")
        let head = try XCTUnwrap(model.openItems?.shown.first)

        model.runItem(head)
        model.runSelectedItem()

        try await wait("the press of the item") { self.pressed() == ["a"] }
    }

    func testReturnOnAPlacedSelectableBlockPressesItsID() async throws {
        try await open("frame=\\nclass=gap-inner\\n\\ntext=song\\nvalue=Night drive\\nselectable=true\\nclose=false\\n\\nbutton=next\\ntitle=Next\\n")
        try await wait("the parts") { self.model.openParts?.selectedPart != nil }
        XCTAssertEqual(model.openParts?.selectedPart?.id, "song")
        XCTAssertEqual(model.openSheet?.targetItem?.run, "song")

        XCTAssertTrue(model.handleKey(ActionKey(name: "return")))

        try await wait("the press of the text") { self.pressed() == ["song"] }
    }

    func testThePointerSelectsAPlacedSelectableBlock() async throws {
        try await open("frame=\\nclass=gap-inner\\n\\nbutton=next\\ntitle=Next\\n\\ntext=song\\nvalue=Night drive\\nselectable=true\\n")
        try await wait("the parts") { self.model.openParts?.selectedPart != nil }
        let song = try XCTUnwrap(model.openParts?.parts.first { $0.id == "song" })

        model.focusPart(song)

        XCTAssertEqual(model.openParts?.selectedPart?.id, "song")
    }

    func testReturnAndAClickOnAnItemWithASwitchFlipItsSwitch() async throws {
        try await open("item=keep\\ntitle=Keep the display on\\npin=bottom\\n\\nfield=display\\nparent=keep\\ntype=bool\\nvalue=true\\n")
        let row = try XCTUnwrap(model.openItems?.selectedItem)
        XCTAssertTrue(row.isToggle)
        XCTAssertTrue(row.isOn)

        model.runSelectedItem()

        try await wait("the flip of the switch") { self.pressed() == ["display false"] }
    }
}
