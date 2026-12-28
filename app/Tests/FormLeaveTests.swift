import XCTest
@testable import OpenspotCore

@MainActor
final class FormLeaveTests: PanelCase {
    private func note() async throws {
        try script("notes", toml: "title = 'Notes'\n\n[on]\n\"openspot.sheet.open\" = true\n\n[actions.add]\ntitle = 'Add'\nclose = false", """
        input=$(cat)
        case "$1" in
          add)
            case $input in
              *input.words=*) ;;
              *) printf 'form=add\\ntitle=Add a Note\\n\\nfield=words\\ntitle=Note\\n' ;;
            esac
            ;;
          *) printf 'item=a\\ntitle=Old note\\n' ;;
        esac
        """)
        await model.reload()
    }

    private func pressAdd() async throws {
        model.press(GlobalKey(spot: "notes", act: .command("add"), trigger: .key(try XCTUnwrap(Shortcut(text: "option+;")))))
        try await wait("the form") { self.model.form?.draft.form.title == "Add a Note" && self.model.openSheetID == "notes" }
    }

    func testAFormOfAShortcutShowsWithThePanelAndLeavesWithIt() async throws {
        try await note()
        try await pressAdd()
        XCTAssertEqual(host.shows, 1)
        XCTAssertFalse(host.motions.contains(.grow(isOpen: true)))
        XCTAssertEqual(model.transition.phase, .open)

        model.cancelForm()

        XCTAssertEqual(host.formsAtDismissal, ["Add a Note"])
        XCTAssertFalse(host.motions.contains(.grow(isOpen: false)))
        XCTAssertFalse(model.isShown)
        XCTAssertNil(model.form)
        XCTAssertNil(model.openSheetID)
    }

    func testASavedFormOfAShortcutLeavesWithThePanel() async throws {
        try await note()
        try await pressAdd()

        model.setFormValue("Call Anna", for: "words")
        model.submitForm()

        try await wait("the end of the form") { self.model.form == nil }
        XCTAssertEqual(host.formsAtDismissal, ["Add a Note"])
        XCTAssertFalse(host.motions.contains(.grow(isOpen: false)))
        XCTAssertNil(model.openSheetID)
        XCTAssertNil(model.formPane.saving)
    }

    func testAFormThatComesBackWithThePersonsPanelLeavesOnlyTheForm() async throws {
        try await note()
        try await pressAdd()
        model.panelWillHide()
        model.panelDidHide()

        showPanel()
        XCTAssertEqual(model.form?.draft.form.title, "Add a Note")
        model.cancelForm()

        XCTAssertNil(model.form)
        XCTAssertNil(model.openSheetID)
        XCTAssertEqual(host.dismissals, 0)
        XCTAssertTrue(model.isShown)
    }

    func testAFormOpenedInThePanelClosesAsTheFormAndLeavesThePanel() async throws {
        try await note()
        showPanel()
        try await pressAdd()
        try await wait("the open sheet") { self.model.transition.phase == .open }
        let rect = try XCTUnwrap(model.formRect)
        host.heldEnds = []

        model.cancelForm()

        XCTAssertNil(model.form)
        XCTAssertEqual(model.closingSheet?.page.form?.form.title, "Add a Note")
        XCTAssertEqual(model.formRect, rect)
        XCTAssertEqual(host.dismissals, 0)
        host.heldEnds?.forEach { $0() }
        XCTAssertNil(model.formRect)
    }
}
