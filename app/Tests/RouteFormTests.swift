import XCTest
@testable import OpenspotCore

@MainActor
final class RouteFormTests: PanelCase {
    private var presses: String {
        folder.appendingPathComponent("presses").path
    }

    private func openAsks() async throws {
        try script("asks", toml: "title = 'Asks'", """
        input=$(cat)
        route=$(printf '%s\\n' "$input" | \(TestSpot.input("route")))
        case "$1 $route" in
          'show custom') printf 'form=wait\\ntitle=How long\\n\\nfield=minutes\\ntitle=Minutes\\n' ;;
          'show ') printf 'item=custom\\ntitle=Custom\\naction=route push custom\\n' ;;
          wait*) printf '%s\\n' "$input" | grep '^input\\.' | sort | tr '\\n' ' ' >> '\(presses)' ;;
        esac
        """)
        await openPanel()
        model.press("asks")
        try await wait("the open list") { self.model.transition.phase == .open && self.titles == ["Custom"] }
        model.runSelectedItem()
        try await wait("the form page") { self.model.form?.draft.form.title == "How long" }
    }

    func testARouteWhosePagePrintsAFormShowsItAsAPushedPage() async throws {
        try await openAsks()

        XCTAssertEqual(model.flow.current?.route, "custom")
        XCTAssertNotNil(model.flow.behind)
    }

    func testReturnOnAFormPageCallsItsActionWithItsValuesAndItsRoute() async throws {
        try await openAsks()

        model.setFormValue("45", for: "minutes")
        model.submitForm()

        try await wait("the action") { ((try? String(contentsOfFile: self.presses, encoding: .utf8)) ?? "").contains("input.minutes=45") }
        XCTAssertEqual(try String(contentsOfFile: presses, encoding: .utf8), "input.minutes=45 input.openspot.route=custom ")
    }

    func testAFormWhoseButtonClosesHidesThePanelAsItIsSentAndLeavesItsPage() async throws {
        try script("asks", toml: "title = 'Asks'\n[actions.wait]", """
        input=$(cat)
        route=$(printf '%s\\n' "$input" | \(TestSpot.input("route")))
        case "$1 $route" in
          'show custom') printf 'form=wait\\ntitle=How long\\n\\nfield=minutes\\ntitle=Minutes\\n\\nbutton=wait\\ntitle=Start\\nclose=true\\n' ;;
          'show ') printf 'item=custom\\ntitle=Custom\\naction=route push custom\\n' ;;
          wait*) printf '%s\\n' "$input" | grep '^input\\.' | sort | tr '\\n' ' ' >> '\(presses)' ;;
        esac
        """)
        await openPanel()
        model.press("asks")
        try await wait("the open list") { self.model.transition.phase == .open && self.titles == ["Custom"] }
        model.runSelectedItem()
        try await wait("the form page") { self.model.form?.draft.form.title == "How long" }
        XCTAssertEqual(host.dismissals, 0)

        model.setFormValue("45", for: "minutes")
        model.submitForm()

        XCTAssertEqual(host.dismissals, 1)
        model.panelWillHide()
        model.panelDidHide()
        XCTAssertNil(model.form)
        XCTAssertNil(model.openSheetID)
        try await wait("the action") { ((try? String(contentsOfFile: self.presses, encoding: .utf8)) ?? "").contains("input.minutes=45") }
        XCTAssertEqual(try String(contentsOfFile: presses, encoding: .utf8), "input.minutes=45 input.openspot.route=custom ")
    }

    func testCancelOnAFormPageGoesBackToTheList() async throws {
        try await openAsks()

        model.cancelForm()

        XCTAssertNil(model.form)
        XCTAssertNil(model.flow.current?.route)
        try await wait("the list") { self.titles == ["Custom"] }
    }

    func testAFormPageWhoseActionGoesBackShowsTheListWithWhatItAdded() async throws {
        let kept = folder.appendingPathComponent("kept").path
        try copyClient()
        takeCalls()
        try script("servers", toml: "title = 'Servers'\n[actions.connect]\nclose = false\ninputs.server = { type = \"text\", required = true }", """
        input=$(cat)
        route=$(printf '%s\\n' "$input" | \(TestSpot.input("route")))
        case "$1 $route" in
          'show add') printf 'form=connect\\ntitle=Add a server\\n\\nfield=server\\ntitle=Server\\n' ;;
          'show ') cat '\(kept)' 2>/dev/null; printf 'item=add\\ntitle=Add a server\\naction=route push add\\n' ;;
          connect*) printf 'item=one\\ntitle=One\\n\\n' > '\(kept)'; '\(client.path)' route back ;;
        esac
        """)
        await openPanel()
        model.press("servers")
        try await wait("the open list") { self.model.transition.phase == .open && self.titles == ["Add a server"] }
        model.runSelectedItem()
        try await wait("the form page") { self.model.form?.draft.form.title == "Add a server" }

        model.setFormValue("https://up.test", for: "server")
        model.submitForm()

        try await wait("the list with what it added") { self.model.form == nil && self.titles == ["One", "Add a server"] }
        XCTAssertNil(model.flow.current?.route)
    }

    func testAFormPageWhoseActionGoesBackAndSelectsARowLandsOnThatRow() async throws {
        try copyClient()
        takeCalls()
        try script("names", toml: "title = 'Names'\n[actions.rename]\nclose = false\ninputs.name = { type = \"text\", required = true }", """
        input=$(cat)
        route=$(printf '%s\\n' "$input" | \(TestSpot.input("route")))
        case "$1 $route" in
          'show rename') printf 'form=rename\\ntitle=Rename\\n\\nfield=name\\ntitle=Name\\n' ;;
          'show ') printf 'item=a\\ntitle=A\\naction=route push rename\\n\\nitem=b\\ntitle=B\\n\\nitem=c\\ntitle=C\\n\\n' ;;
          rename*) '\(client.path)' route back; '\(client.path)' select c ;;
        esac
        """)
        await openPanel()
        model.press("names")
        try await wait("the open list") { self.model.transition.phase == .open && self.titles == ["A", "B", "C"] }
        model.runSelectedItem()
        try await wait("the form page") { self.model.form?.draft.form.title == "Rename" }

        model.setFormValue("Cee", for: "name")
        model.submitForm()

        try await wait("the list with the row selected; form \(self.model.form?.draft.form.title ?? "none"), titles \(self.titles), selected \(self.model.openItems?.selectedItem?.run ?? "none"), route \(self.model.flow.current?.route ?? "root")") { self.model.form == nil && self.model.openItems?.selectedItem?.run == "c" }
        XCTAssertNil(model.flow.current?.route)
    }
}
