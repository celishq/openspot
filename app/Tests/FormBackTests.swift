import XCTest
@testable import OpenspotCore

@MainActor
final class FormBackTests: PanelCase {
    override func setUp() async throws {
        try await super.setUp()
        try copyClient()
        takeCalls()
    }

    func testEscOnAPushedFormLeavesFromTheFormAndNotFromAnEmptyList() async throws {
        try script("feeds", toml: "title = 'Feeds'", """
        os='\(client.path)'
        input=$(cat)
        page=$(printf '%s\\n' "$input" | \(TestSpot.input("route")))
        case "$1" in
          show)
            if [ "$page" = new ]; then
              printf 'form=follow\\ntitle=New feed\\n\\nfield=url\\ntitle=Link\\nrequired=true\\n'
            else
              printf 'frame=\\ndetail=No feeds yet\\n\\nbox=list\\nrole=list\\nnew=new\\n\\nbutton=new\\ntitle=New feed\\nshortcut=cmd+n\\nscope=spot\\nclose=false\\n'
            fi
            ;;
          new) "$os" route push new --title "New feed" ;;
        esac
        """)
        await openPanel()
        model.press("feeds")
        try await wait("the first page") { self.model.transition.phase == .open && self.titles == ["New feed"] }
        model.runSelectedItem()
        try await wait("the form, landed") { self.model.form?.route == "new" && !self.model.isStepping }
        let formRect = try XCTUnwrap(model.formPane.rect)

        model.cancelForm()

        XCTAssertEqual(model.flowEdges.from, formRect)
        XCTAssertNil(model.flowEdges.leavingPage)
        XCTAssertEqual(titles, ["New feed"])
    }
}
