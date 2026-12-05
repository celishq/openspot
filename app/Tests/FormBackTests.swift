import XCTest
@testable import OpenspotCore

@MainActor
final class FormBackTests: PanelCase {
    private var client: URL!

    override func setUp() async throws {
        try await super.setUp()
        client = folder.appendingPathComponent("A.app/Contents/Helpers/openspot")
        try FileManager.default.createDirectory(at: client.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: Bundle(for: Self.self).bundleURL.deletingLastPathComponent().appendingPathComponent("openspot"), to: client)
        model.runs.api = CommandAPI(mac: Mac(), places: model.files, app: ModelApp(model: model), runs: model.runs)
    }

    func testEscOnAPushedFormLeavesFromTheFormAndNotFromAnEmptyList() async throws {
        try script("feeds", toml: "title = 'Feeds'\npages = ['new']", """
        os='\(client.path)'
        input=$(cat)
        page=$(printf '%s\\n' "$input" | sed -n 's/^input\\.openspot\\.route=//p')
        case "$1" in
          show)
            if [ "$page" = new ]; then
              printf 'frame=new\\ntype=form\\ntitle=New feed\\n\\nfield=url\\ntitle=Link\\nrequired=true\\n'
            else
              printf 'frame=\\ndetail=No feeds yet\\n\\nbutton=new\\ntitle=New feed\\nshortcut=cmd+n\\nscope=spot\\nclose=false\\n'
            fi
            ;;
          new) "$os" route push new --title "New feed" ;;
        esac
        """)
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        model.press("feeds")
        try await wait("the first page") { self.model.transition.phase == .open && self.titles == ["New feed"] }
        model.runSelectedItem()
        try await wait("the form, landed") { self.model.form?.route == "new" && !self.model.isStepping }
        let formRect = try XCTUnwrap(model.formRect)

        model.cancelForm()

        XCTAssertEqual(model.flowEdges.from, formRect)
        XCTAssertNil(model.flowEdges.leavingPage)
        XCTAssertEqual(titles, ["New feed"])
    }
}
