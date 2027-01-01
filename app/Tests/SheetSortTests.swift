import XCTest
@testable import OpenspotCore

@MainActor
final class SheetSortTests: PanelCase {
    override func setUp() async throws {
        try await super.setUp()
        try script("orders", toml: "title = 'Orders'\n\n\(TestSpot.sheet)\n\"openspot.sheet.text\" = true\n\"openspot.sheet.more\" = true", """
        input=$(cat)
        case "$1:$input" in openspot.sheet.more:*) ;; *openspot.sort=name*) exit 1 ;; esac
        sort=$(printf '%s\\n' "$input" | \(TestSpot.input("sort")))
        words=$(printf '%s\\n' "$input" | \(TestSpot.input("value")))
        printf 'frame=\\n\\nbox=list\\nrole=list\\ncolumn.name=Name\\ncolumn.total=Total\\nnumbers=total\\nsort=%s\\n\\n' "$sort"
        case "$1:$sort" in
          openspot.sheet.more:*) printf 'item=z\\nparent=list\\ntitle=more %s\\n' "$sort" ;;
          *:-total) printf 'item=b\\nparent=list\\ntitle=B %s\\n\\nitem=a\\nparent=list\\ntitle=A\\n' "$words" ;;
          *) printf 'item=a\\nparent=list\\ntitle=A %s\\n\\nitem=b\\nparent=list\\ntitle=B\\n' "$words" ;;
        esac
        """)
        await model.reload()
        model.float("orders")
        try await wait("the float") { self.names == ["A", "B"] }
    }

    private var run: SpotRun {
        get throws { try XCTUnwrap(model.runsByID["orders"]) }
    }

    private var names: [String]? {
        model.runsByID["orders"]?.list.shown.map { $0.title.trimmingCharacters(in: .whitespaces) }
    }

    func testASortAsksTheSpotAndGoesOnThroughASearchAndMoreRows() async throws {
        try run.list.moveLine(by: 1)
        model.sortRows(of: "orders", by: "total")
        XCTAssertTrue(try run.list.sorting.isWaiting)
        try await wait("the sorted rows") { self.names == ["B", "A"] }
        XCTAssertEqual(try run.list.selected, 0)

        try run.more()
        try await wait("more of them") { self.names == ["B", "A", "more -total"] }

        try run.search("x")
        try await wait("the search in that order") { self.names == ["B x", "A"] }

        model.sortRows(of: "orders", by: "total")
        try await wait("the other way") { self.names == ["A x", "B"] }
        XCTAssertEqual(try run.list.columns?.sort?.text, "total")
    }

    func testASecondPressBeforeTheAnswerTurnsTheSortRound() async throws {
        model.sortRows(of: "orders", by: "total")
        model.sortRows(of: "orders", by: "total")
        XCTAssertEqual(try run.list.sorting.asked?.text, "total")
        try await wait("the last sort asked for") { try self.run.list.columns?.sort?.text == "total" }
        XCTAssertEqual(names, ["A", "B"])
    }

    func testASortThatFailsKeepsTheOrderBeforeItAndStillLoadsMore() async throws {
        model.sortRows(of: "orders", by: "total")
        try await wait("the sorted rows") { self.names == ["B", "A"] }
        for (words, rows) in [("", ["B", "A"]), ("x", ["B x", "A"])] {
            try run.search(words)
            try await wait("the rows of \(words)") { self.names == rows }

            model.sortRows(of: "orders", by: "name")
            try await wait("the failure") { try !self.run.list.sorting.isWaiting }
            XCTAssertEqual(try run.list.sorting.asked?.text, "-total")

            try run.more()
            try await wait("more in the old order") { self.names?.last == "more -total" }
        }
    }

    func testTheMenuOfARowSortsByEachColumnOnceYouTypeForIt() async throws {
        let entry = try XCTUnwrap(model.card(id: "orders"))
        let target = try SpotsModel.Target(entry: entry, item: run.list.shown.first, in: .float)
        XCTAssertEqual(sorts(on: target), [])
        XCTAssertEqual(sorts(on: target, for: "sort").map(\.title), ["Sort By › Name", "Sort By › Total"])

        model.run(try XCTUnwrap(sorts(on: target, for: "sort tot").first?.action), on: target)

        try await wait("the sorted rows") { self.names == ["B", "A"] }
        XCTAssertEqual(sorts(on: target, for: "sort").map(\.title), ["Sort By › Name", "Sort By › Total ↓"])
    }

    private func sorts(on target: SpotsModel.Target, for words: String = "") -> [ActionMenu.Row] {
        var menu = model.actionMenu(on: target)
        menu?.search(words)
        return menu?.shown.filter { $0.title.hasPrefix("Sort By") } ?? []
    }

    func testAFloatOfATableOpensWideAndCanBeMadeNarrow() {
        XCTAssertEqual(model.floatWindow(of: "orders").width, SpotTokens.tableFloatWidth)
        model.resizeFloat("orders", to: .zero)
        XCTAssertEqual(model.floatWindow(of: "orders"), SpotTokens.floatMinSize)
    }
}
