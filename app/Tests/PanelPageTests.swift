import XCTest
@testable import OpenspotCore

@MainActor
final class PanelPageTests: PanelCase {
    private func openForm(onPage: Bool = false) async throws {
        try script("list", toml: "title = 'List'\n[actions.rename]\nclose = false", """
        page=$(\(TestSpot.input("route")))
        case "$1" in
          rename) printf 'form=rename\\ntitle=Rename\\n\\nfield=name\\ntitle=Name\\n' ;;
          *) printf 'item=a\\ntitle=%s\\naction=route push a\\n\\nbutton=rename\\ntitle=Rename\\nshortcut=cmd+r\\nclose=false\\n' "Page ${page:-first}" ;;
        esac
        """)
        try script("other", toml: "title = 'Other'", "printf 'item=o\\ntitle=Other\\n'")
        await openPanel()
        model.press("list")
        try await wait("the list") { self.model.transition.phase == .open && self.titles == ["Page first"] }
        guard onPage else { return try await rename() }
        model.runSelectedItem()
        try await wait("the page") { self.titles == ["Page a"] && !self.model.isStepping }
        try await rename()
    }

    private func rename() async throws {
        XCTAssertTrue(model.handleKey(ActionKey(name: "r", isCommand: true)))
        try await wait("the form") { self.model.form?.action.id == "rename" }
    }

    func testAFormEndsWithTheSheetItCovers() async throws {
        try await openForm()

        XCTAssertTrue(model.leave("list"))

        XCTAssertNil(model.form)
        XCTAssertEqual(model.mode, .panel)
    }

    func testAFormEndsWhenADragFromAnotherAppOpensThePanel() async throws {
        try await openForm()

        model.prepareForDrag()

        XCTAssertNil(model.form)
    }

    func testAFormOfAnActionEndsWithThePageItCovers() async throws {
        try await openForm(onPage: true)

        XCTAssertTrue(model.popPage())

        XCTAssertNil(model.form)
        try await wait("the first page") { self.titles == ["Page first"] }
        XCTAssertEqual(model.mode, .sheet)
    }

    func testAFormEndsWhenAnotherSpotTakesItsPlace() async throws {
        try await openForm()

        XCTAssertTrue(model.push(FlowSheet(spot: "other")))
        try await wait("the other") { self.model.openSheetID == "other" }

        XCTAssertNil(model.form)
    }

    func testAFormStaysThroughAShortHide() async throws {
        try await openForm()

        model.panelWillHide()
        model.panelDidHide()
        showPanel()

        XCTAssertEqual(model.form?.action.id, "rename")
        XCTAssertEqual(model.openSheetID, "list")
    }

    func testASwipeStepsNoPageUnderAForm() async throws {
        try await openForm(onPage: true)

        XCTAssertFalse(model.swipe(by: -1))

        XCTAssertEqual(model.flow.current?.route, "a")
        XCTAssertNotNil(model.form)
    }

    func testASwipeStepsNoPageUnderTheMenuAndGoesBackWithNone() async throws {
        try await openList()
        try await openPage()
        openMenu()
        XCTAssertFalse(model.swipe(by: -1))
        XCTAssertEqual(model.flow.current?.route, "a")
        model.closeMenu()

        XCTAssertTrue(model.swipe(by: -1))

        XCTAssertNil(model.flow.current?.route)
    }

    private func openMenu() {
        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))
        XCTAssertNotNil(model.menu)
    }

    func testTheMenuOfARowEndsWhenItsSheetCloses() async throws {
        try await openList()
        openMenu()

        XCTAssertTrue(model.leave("list"))

        XCTAssertNil(model.menu)
    }

    func testTheMenuOfARowEndsWhenAnotherSheetTakesItsPlace() async throws {
        try await openList()
        openMenu()

        XCTAssertTrue(model.push(FlowSheet(spot: "other")))
        try await wait("the other") { self.model.openSheetID == "other" }

        XCTAssertNil(model.menu)
    }

    func testTheMenuOfARowEndsWhenItsSpotPushesAPage() async throws {
        try await openList()
        openMenu()

        XCTAssertTrue(model.push(FlowSheet(spot: "list", route: "a")))
        try await wait("the page") { self.titles == ["Detail a"] }

        XCTAssertNil(model.menu)
    }
}
