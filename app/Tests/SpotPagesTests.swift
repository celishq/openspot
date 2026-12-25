import XCTest
@testable import OpenspotCore

@MainActor
final class SpotPagesTests: SpotRunsCase {
    private func titles(_ run: SpotRun) -> [String] {
        run.list.shown.map(\.title)
    }

    func testAReadThatWaitsForThePageYouLeaveDoesNotReadTheNextPageAgain() async throws {
        try script(toml: "", "page=$(\(TestSpot.input("route")))\necho \"${page:-none}\" >> '\(path("pages"))'\nprintf 'item=a\\ntitle=Page %s\\n---\\n' \"${page:-first}\"\n[ -n \"$page\" ] || exec /bin/sleep 600")
        let sheet = try sheet()
        runs.panelOpened()
        sheet.open(onReady: {})
        try await wait("the rows of the first page, whose read goes on") { self.titles(sheet) == ["Page first"] }
        sheet.show(need: .change)

        sheet.show(FlowSheet(spot: sheet.spot.id, route: "detail"))

        try await wait("the page") { self.titles(sheet) == ["Page detail"] && !self.runs.isShowing }
        XCTAssertEqual(log("pages"), ["none", "detail"])
    }

    func testAPageThatComesBackShowsItsRowsAtOnceAndReadsAgain() async throws {
        try script(toml: "", "page=$(\(TestSpot.input("route")))\nprintf 'item=a\\ntitle=Page %s\\n' \"${page:-first}\"")
        let sheet = try sheet()
        runs.panelOpened()
        sheet.open(onReady: {})
        try await wait("the first sheet") { self.titles(sheet) == ["Page first"] }
        sheet.show(FlowSheet(spot: sheet.spot.id, route: "detail"))
        try await wait("the page") { self.titles(sheet) == ["Page detail"] }
        XCTAssertEqual(sheet.route, "detail")
        try await wait("the end of the read") { !self.runs.isShowing }

        sheet.show(FlowSheet(spot: sheet.spot.id))

        XCTAssertEqual(titles(sheet), ["Page first"])
        try await wait("the read of the first sheet") { self.log().count == 3 }
    }

    func testTheSearchWordsOfEachPageShowWhenItAnswersAndAtOnceOnTheWayBack() async throws {
        try script(toml: "title = 'Trips'", "page=$(\(TestSpot.input("route")))\nprintf 'field=find\\nvariant=search\\nplaceholder=Search %s\\n\\nitem=a\\ntitle=A\\n' \"${page:-first}\"")
        let sheet = try sheet()
        let words = { SpotsModel.Entry(spot: sheet.spot, run: sheet).searchWord }
        XCTAssertEqual(words(), "trips")
        runs.panelOpened()
        sheet.open(onReady: {})
        try await wait("the words of the first page") { words() == "first" }

        sheet.show(FlowSheet(spot: sheet.spot.id, route: "detail"))
        XCTAssertEqual(words(), "first")
        try await wait("the words of the next page") { words() == "detail" }
        sheet.show(FlowSheet(spot: sheet.spot.id))

        XCTAssertEqual(words(), "first")
    }

    func testARowSelectedWhileThePageItLeavesStillShowsLandsOnTheListItGoesBackTo() async throws {
        try script(toml: "", """
        page=$(\(TestSpot.input("route")))
        echo "${page:-none}" >> '\(path("pages"))'
        case "$page" in
          rename) printf 'form=rename\\ntitle=Rename\\n\\nfield=name\\ntitle=Name\\n' ;;
          *) printf 'item=a\\ntitle=A\\n\\nitem=b\\ntitle=B\\n\\nitem=c\\ntitle=C\\n' ;;
        esac
        """)
        let sheet = try sheet()
        runs.panelOpened()
        sheet.open(onReady: {})
        try await wait("the list") { self.titles(sheet) == ["A", "B", "C"] }
        sheet.show(FlowSheet(spot: sheet.spot.id, route: "rename"))
        try await wait("the form page") { self.log("pages") == ["none", "rename"] && !self.runs.isShowing }

        sheet.show(selecting: "c", need: .change)
        try await wait("the second read of the form page") { self.log("pages") == ["none", "rename", "rename"] && !self.runs.isShowing }
        sheet.show(FlowSheet(spot: sheet.spot.id))

        try await wait("the list on c") { self.log("pages").count == 4 && !self.runs.isShowing }
        XCTAssertEqual(sheet.list.selectedItem?.run, "c")
    }

    func testAPressOnAPageNamesItToo() async throws {
        try script(toml: "", "[ \"$1\" = go ] && echo \"$(\(TestSpot.input("route")))\" >> '\(path("pages"))'\nprintf 'button=go\\ntitle=Go\\nscope=spot\\n\\ntext=a\\nvalue=A\\n'")
        let sheet = try sheet()
        runs.panelOpened()
        sheet.open(onReady: {})
        sheet.show(FlowSheet(spot: sheet.spot.id, route: "detail"))
        try await wait("the page") { !sheet.spot.frameActions.isEmpty && !self.runs.isShowing }

        sheet.run(try XCTUnwrap(sheet.spot.frameActions.first), item: nil)

        try await wait("the press") { self.log("pages") == ["detail"] }
    }

    func testAStayingScriptGetsThePageWithEachCall() async throws {
        try script(toml: "stay = true", """
        while IFS= read -r line; do
          printf '%s\\n' "$line" >> '\(path("blocks"))'
          case "$line" in
            call=*) id=${line#call=} ;;
            '') printf 'end=%s\\n\\ntext=a\\nvalue=A\\n---\\n' "$id" ;;
          esac
        done
        """)
        let sheet = try sheet()
        runs.panelOpened()
        sheet.open(onReady: {})
        try await wait("the first read") { self.blocks(ids: true).count == 1 }

        sheet.show(FlowSheet(spot: sheet.spot.id, route: "detail"))

        try await wait("the read of the page") { self.blocks(ids: true).last?.contains("route=detail") == true }
        XCTAssertFalse(blocks(ids: true)[0].contains("route="))
    }

    func testAnInlineScriptGetsThePage() async throws {
        let url = folder.spotFile("script", extension: "js")
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try "export default { async show({ \"openspot.route\": route }) { return `item=a\\ntitle=Page ${route || 'first'}\\n` } }\n".writeInline(to: url, toml: "")
        let sheet = try sheet()
        runs.panelOpened()
        sheet.open(onReady: {})
        try await wait("the first sheet") { self.titles(sheet) == ["Page first"] }

        sheet.show(FlowSheet(spot: sheet.spot.id, route: "detail"))

        try await wait("the page") { self.titles(sheet) == ["Page detail"] }
    }
}
