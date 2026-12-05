import XCTest
@testable import OpenspotCore

@MainActor
final class FlowMoveTests: PanelCase {
    private var client: URL!

    override func setUp() async throws {
        try await super.setUp()
        client = folder.appendingPathComponent("A.app/Contents/Helpers/openspot")
        try FileManager.default.createDirectory(at: client.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: Bundle(for: Self.self).bundleURL.deletingLastPathComponent().appendingPathComponent("openspot"), to: client)
        model.runs.api = CommandAPI(mac: Mac(), places: model.files, app: ModelApp(model: model), runs: model.runs)
    }

    func openFlowSpot() async throws {
        try writeFlow()
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        model.press("flow")
        try await wait("the flow") { self.model.transition.phase == .open && self.titles == ["Page first"] && self.model.sheets["flow"]?.spot.frameActions.count == 5 }
    }

    private func writeFlow() throws {
        try script("flow", toml: "title = 'Flow'\npages = ['n*', 'swapped']", """
        os='\(client.path)'
        page=$(sed -n 's/^input\\.openspot\\.route=//p')
        case "$1" in
          show) printf 'button=done\\ntitle=Done\\nscope=spot\\n\\nbutton=top\\ntitle=Top\\nscope=spot\\n\\nbutton=next\\ntitle=Next\\nscope=spot\\n\\nbutton=swap\\ntitle=Swap\\nscope=spot\\n\\nbutton=leave\\ntitle=Leave\\nscope=spot\\n\\nitem=x\\ntitle=Page %s\\n' "${page:-first}" ;;
          done) "$os" route back ;;
          top) "$os" route back --root ;;
          leave) "$os" route close ;;
          next) "$os" route push "n${#page}" ;;
          swap) "$os" route push swapped --replace ;;
        esac
        """)
    }

    private func openFlowSheetInPlace() async throws {
        try await wait("the flow over the list") { self.model.openSheetID == "flow" && self.titles == ["Page first"] && self.model.sheets["flow"]?.spot.frameActions.count == 5 }
    }

    private func pressFlow(_ id: String) throws {
        let sheet = try XCTUnwrap(model.sheets["flow"])
        sheet.run(try XCTUnwrap(sheet.spot.frameActions.first { $0.id == id }), item: nil)
    }

    func testAPressPushesAPageOfItsSpotAndGoesBackAndToTheFirstSheet() async throws {
        try await openFlowSpot()

        try pressFlow("next")
        try await wait("the first page") { self.titles == ["Page n0"] }
        try pressFlow("next")
        try await wait("the second page") { self.titles == ["Page n2"] }
        try pressFlow("done")
        try await wait("the first page again") { self.titles == ["Page n0"] }
        try pressFlow("next")
        try await wait("the second page again") { self.titles == ["Page n2"] && self.model.flow.pages.count == 3 }
        try pressFlow("top")

        try await wait("the first sheet") { self.titles == ["Page first"] && self.model.flow.index == 0 }
    }

    func testAPressThatReplacesTakesThePlaceOfThePageThatShows() async throws {
        try await openFlowSpot()
        try pressFlow("next")
        try await wait("the first page") { self.titles == ["Page n0"] }

        try pressFlow("swap")

        try await wait("the swapped page") { self.titles == ["Page swapped"] }
        XCTAssertEqual(model.flow.pages, [FlowSheet(spot: "flow"), FlowSheet(spot: "flow", route: "swapped")])
    }

    func testAllOnTheFirstSheetStaysAndOnePopReturnsToTheSpotThatPushedIt() async throws {
        try writeFlow()
        try await openList()
        XCTAssertTrue(model.push(FlowSheet(spot: "flow")))
        try await openFlowSheetInPlace()

        try pressFlow("top")
        try await wait("the end of the press") { self.model.sheets["flow"]?.calls.isEmpty == true && !self.model.runs.isShowing }
        XCTAssertEqual(model.openSheetID, "flow")

        try pressFlow("done")

        try await wait("the list") { self.model.openSheetID == "list" && self.titles == ["A"] }
        XCTAssertNil(model.flow.ahead)
    }

    func testOnePopOnAFirstSheetWithNothingBehindItGoesBackToThePanel() async throws {
        try await openFlowSpot()
        XCTAssertNil(model.flow.behind)

        try pressFlow("done")

        try await wait("the panel") { self.model.openSheetID == nil }
    }

    func testCloseFromAPageWithNothingBehindItsSpotGoesToThePanelWithNoStepBack() async throws {
        try await openFlowSpot()
        try pressFlow("next")
        try await wait("the first page") { self.titles == ["Page n0"] }
        try pressFlow("next")
        try await wait("the second page") { self.titles == ["Page n2"] && self.model.flowEdges.from == nil }
        host.edgeChanges = []

        try pressFlow("leave")

        try await wait("the panel") { self.model.openSheetID == nil }
        XCTAssertNil(host.edgeChanges.first { $0.edges.from != nil })
        XCTAssertEqual(model.flow.pages, [])
    }

    func testASheetThatClosesKeepsItsPageUntilItsMotionEnds() async throws {
        try await openFlowSpot()
        try pressFlow("next")
        try await wait("the first page") { self.titles == ["Page n0"] && self.model.flowEdges.from == nil }
        host.heldEnds = []

        try pressFlow("leave")

        try await wait("the close") { self.model.openSheetID == nil }
        XCTAssertNil(model.sheets["flow"]?.route)
        XCTAssertEqual(model.closingSheet?.page.route, "n0")
        XCTAssertEqual(model.closingSheet?.page.list.all.map(\.title), ["Page n0"])
        let ends = host.heldEnds ?? []
        host.heldEnds = nil
        ends.forEach { $0() }
        XCTAssertNil(model.closingSheet)
    }

    func testCloseFromAPageGoesBackToTheSpotThatPushedItInOneStep() async throws {
        try writeFlow()
        try await openList()
        XCTAssertTrue(model.push(FlowSheet(spot: "flow")))
        try await openFlowSheetInPlace()
        try pressFlow("next")
        try await wait("the first page") { self.titles == ["Page n0"] && self.model.flowEdges.from == nil }
        host.edgeChanges = []

        try pressFlow("leave")

        try await wait("the list") { self.model.openSheetID == "list" && self.titles == ["A"] && self.model.flowEdges.from == nil }
        XCTAssertEqual(host.edgeChanges.filter { $0.edges.sheetStart != nil }.count, 1)
        XCTAssertEqual(model.flow.pages, [FlowSheet(spot: "list")])
    }

    func testTheCommandStepsBackOnlyWithinTheSpotThatShows() async throws {
        try await openList()
        try await openPage()

        XCTAssertFalse(model.pop(in: "other"))
        XCTAssertTrue(model.pop(in: "list"))

        try await wait("the sheet before") { self.titles == ["A"] }
        XCTAssertFalse(model.pop(in: "list"))
    }

    func testAnActionOnASearchRowThatPushesAPageOpensItsSpotAtThatPageAndTheRowStaysInTheSearch() async throws {
        try script("apps", toml: "title = 'Apps'\nplaces = ['panel', 'search']\npages = ['uninstall:*']\n[on]\n\"openspot.panel.open\" = true", """
        os='\(client.path)'
        stdin=$(cat)
        page=$(printf '%s\\n' "$stdin" | sed -n 's/^input\\.openspot\\.route=//p')
        case "$1" in
          show) if [ -n "$page" ]; then printf 'item=f\\ntitle=Files of %s\\n' "$page"; else printf 'button=uninstall\\ntitle=Uninstall\\nclose=false\\n\\nitem=zed\\ntitle=Zed\\n'; fi ;;
          uninstall) "$os" route push "uninstall:$(printf '%s\\n' "$stdin" | sed -n 's/^input\\.openspot\\.item=//p')" --title 'Uninstall Zed' ;;
        esac
        """)
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        model.query = "zed"
        try await wait("the search row") { self.model.visible.contains { $0.id == "apps\nzed" } }
        model.selected = model.visible.firstIndex { $0.id == "apps\nzed" } ?? 0
        model.openMenu(on: try XCTUnwrap(model.target))
        let row = try XCTUnwrap(model.menu?.shown.firstIndex { $0.title == "Uninstall" })

        model.pressMenu(row: row)

        try await wait("the page") { self.model.openSheetID == "apps" && self.titles == ["Files of uninstall:zed"] }
        XCTAssertEqual(model.flow.current, FlowSheet(spot: "apps", route: "uninstall:zed", title: "Uninstall Zed"))
        XCTAssertTrue(model.handleKey(escape))
        try await wait("the search") { self.model.openSheetID == nil }
        model.query = "zed"
        try await wait("the row in the search again") { self.model.visible.contains { $0.id == "apps\nzed" } }
    }

    func testAPushOfAPageThatTheSpotDoesNotTakeMovesNothingAndSaysSo() async throws {
        try await openList()
        try script("narrow", toml: "title = 'Narrow'\npages = ['ok:*']", "printf 'item=n\\ntitle=N\\n'")
        await model.reload()

        XCTAssertTrue(model.push(FlowSheet(spot: "narrow", route: "bad")))

        XCTAssertEqual(model.openSheetID, "list")
        XCTAssertEqual(host.notes.last, "Narrow takes no page bad. Add bad to the pages of its spot.toml")
    }
}
