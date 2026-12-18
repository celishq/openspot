import XCTest
@testable import OpenspotCore

@MainActor
final class ActionFormTests: PanelCase {
    func testACommandThatSaysCloseFalseLeavesThePanelShownAndOneThatClosesHidesIt() async throws {
        try "exit 0\n".writeScript(to: core.appendingPathComponent("openspot.spot/tidy.sh"), toml: """
        title = "Tidy"

        [actions.stay]
        title = "Stay"
        close = false

        [actions.go]
        title = "Go"
        """)
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        let entry = try XCTUnwrap(model.entries.first { $0.spot.name == "Tidy" })
        let command = { (id: String) in try XCTUnwrap(entry.spot.commands.first { $0.id == id }) }

        model.run(CommandAction.command(try command("stay")), on: SpotsModel.Target(entry: entry, item: nil))
        XCTAssertEqual(host.dismissals, 0)

        model.run(CommandAction.command(try command("go")), on: SpotsModel.Target(entry: entry, item: nil))
        XCTAssertEqual(host.dismissals, 1)
    }

    func testAPressOfAnActionWithAnEmptyRequiredInputOpensNoFormAndSaysWhatTheSpotMustDo() async throws {
        let given = folder.appendingPathComponent("given").path
        try script("snooze", toml: """
        title = "Snooze"

        [actions.snooze]
        title = "Snooze Tab"
        inputs.url = { type = "url", required = true, description = "The tab to snooze" }
        """, """
        echo "$1" > '\(given)'
        """)
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        let entry = try XCTUnwrap(model.entry("snooze"))
        let offer = try XCTUnwrap(entry.spot.commands.first { $0.id == "snooze" })

        model.run(CommandAction.command(offer), on: SpotsModel.Target(entry: entry, item: nil))

        try await wait("the failure") { self.host.notes.contains { $0.contains("needs url") } }
        XCTAssertNil(model.form)
        XCTAssertFalse(FileManager.default.fileExists(atPath: given))
        XCTAssertEqual(host.notes.last { $0.contains("needs url") }, "Snooze failed. Snooze Tab needs url, which is a URL, such as https://example.com. To ask people for it, Snooze prints a form when it's missing.")
    }

    func testAFormOfASearchRowWhoseCardIsOffThePanelGrowsFromThatRow() async throws {
        try script("links", toml: "title = 'Links'\nplaces = ['card', 'search']\n[actions.edit]", """
        input=$(cat)
        case "$1" in
          edit)
            case $input in
              *input.title=*) ;;
              *) printf 'form=edit\\ntitle=Edit link\\n\\nfield=title\\ntitle=Name\\n' ;;
            esac
            ;;
          *) printf 'button=edit\\ntitle=Edit\\nclose=false\\n\\nitem=gh\\ntitle=Openspot (github)\\n' ;;
        esac
        """)
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        model.query = "openspot github"
        try await wait("the row") { self.model.visible.contains { $0.item?.run == "gh" } }
        let row = try XCTUnwrap(model.visible.first { $0.item?.run == "gh" })
        XCTAssertFalse(model.visible.contains { $0.id == "links" })
        model.selection = .card(try XCTUnwrap(model.visible.firstIndex { $0.id == row.id }))
        try await wait("the edit button") { self.model.entry("links")?.spot.frameActions.contains { $0.id == "edit" } == true }
        let entry = try XCTUnwrap(model.entry("links"))
        let edit = try XCTUnwrap(entry.spot.frameActions.first { $0.id == "edit" })

        model.run(edit, on: SpotsModel.Target(entry: entry, item: row.item))

        try await wait("the form in its sheet") { self.model.form?.draft.form.title == "Edit link" && self.model.transition.id == "links" }
        XCTAssertEqual(SpotSheetCard.of("links", in: model)?.id, row.id)
    }

    func testASaveOfAFormThatOpenedItsSheetClosesTheSheet() async throws {
        try script("links", toml: "title = 'Links'\nplaces = ['card', 'search']\n[actions.edit]", """
        input=$(cat)
        case "$1" in
          edit)
            case $input in
              *input.title=*) ;;
              *) printf 'form=edit\\ntitle=Edit link\\n\\nfield=title\\ntitle=Name\\n' ;;
            esac
            ;;
          *) printf 'button=edit\\ntitle=Edit\\nclose=false\\n\\nitem=gh\\ntitle=Openspot (github)\\n' ;;
        esac
        """)
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        model.query = "openspot github"
        try await wait("the row") { self.model.visible.contains { $0.item?.run == "gh" } }
        let row = try XCTUnwrap(model.visible.first { $0.item?.run == "gh" })
        model.selection = .card(try XCTUnwrap(model.visible.firstIndex { $0.id == row.id }))
        try await wait("the edit button") { self.model.entry("links")?.spot.frameActions.contains { $0.id == "edit" } == true }
        let entry = try XCTUnwrap(model.entry("links"))
        model.run(try XCTUnwrap(entry.spot.frameActions.first { $0.id == "edit" }), on: SpotsModel.Target(entry: entry, item: row.item))
        try await wait("the form in its sheet") { self.model.form?.draft.form.title == "Edit link" && self.model.openSheetID == "links" }

        model.setFormValue("Openspot", for: "title")
        model.submitForm()

        try await wait("the closed sheet") { self.model.form == nil && self.model.openSheetID == nil }
        XCTAssertEqual(host.dismissals, 0)
    }
}
