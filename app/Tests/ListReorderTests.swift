import XCTest
@testable import OpenspotCore

@MainActor
final class ListReorderTests: PanelCase {
    private var calls: URL { folder.appendingPathComponent("calls") }

    private func openOrderedList(reorder: String = "reorder=order\\n", newRow: Bool = false, isRefused: Bool = false) async throws {
        try script("list", toml: "title = 'List'\n\n\(TestSpot.sheet)\(newRow ? "\n[actions.add]" : "")", """
        case "$1" in
          order)
            input=$(cat)
            field() { printf '%s\\n' "$input" | sed -n "s/^input\\.openspot\\.$1=//p"; }
            printf '%s,%s,%s\\n' "$(field item)" "$(field before)" "$(field after)" >> '\(calls.path)'
            \(isRefused ? "echo 'The order stays.' >&2; exit 1" : ":") ;;
          *) printf 'box=list\\nrole=list\\n\(newRow ? "new=add\\n" : "")\(reorder)\\nitem=a\\nparent=list\\ntitle=A\\n\\nitem=b\\nparent=list\\ntitle=B\\n\\ntext=head\\nparent=list\\nclass=font-section\\nvalue=Work\\n\\nbox=work\\nparent=list\\n\\nitem=c\\nparent=work\\ntitle=C\\n' ;;
        esac
        """)
        await openPanel()
        model.press("list")
        try await wait("the open list") { self.model.openItems?.shown.count == (newRow ? 4 : 3) }
    }

    override func runs(files: AppPlaces) -> SpotRuns {
        let host = host!
        return SpotRuns(environment: runEnvironment, opening: SheetOpening(motionLength: motionLength), clock: runClock, stopPause: stopPause, recent: { _ in ["b"] }, prepare: { await host.prepare($0, glyphs: $1) }, timeline: files.timeline)
    }

    func testAnItemOpenedLastStaysInItsPlace() async throws {
        try await openOrderedList()

        XCTAssertEqual(order, ["a", "b", "c"])
    }

    private var order: [String]? {
        model.openItems?.shown.map(\.run)
    }

    private func sent() -> [String] {
        ((try? String(contentsOf: calls, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)
    }

    func testCommandAndAnArrowMoveTheRowAndTellTheSpotItsNewNeighbour() async throws {
        try await openOrderedList()

        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "down", isCommand: true)))

        XCTAssertEqual(order, ["b", "a", "c"])
        XCTAssertEqual(model.openItems?.selectedItem?.run, "a")
        try await wait("the move") { self.sent() == ["a,,b"] }
    }

    func testQuickStepsOfOneRowTellTheSpotOnlyItsLastPlaceAcrossAHeading() async throws {
        try await openOrderedList()

        for _ in 0..<3 { XCTAssertTrue(model.handlePanelKey(ActionKey(name: "down", isCommand: true))) }

        XCTAssertEqual(order, ["b", "c", "a"])
        XCTAssertEqual(model.openItems?.selectedItem?.section, "Work")
        try await wait("the move") { self.sent() == ["a,,c"] }
    }

    func testAMoveThatFailsPutsTheRowBack() async throws {
        try await openOrderedList(isRefused: true)

        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "down", isCommand: true)))
        XCTAssertEqual(order, ["b", "a", "c"])

        try await wait("the old order") { self.order == ["a", "b", "c"] }
    }

    func testAMoveIsSentWhenTheSheetCloses() async throws {
        try await openOrderedList()

        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "down", isCommand: true)))
        model.closeSheet(moving: false)

        try await wait("the move") { self.sent() == ["a,,b"] }
    }

    func testCommandAndAnArrowStepOffARowThatCannotMove() async throws {
        try await openOrderedList(reorder: "reorder=order\\n\\nbutton=add\\ntitle=New\\nscope=spot\\n", newRow: true)
        XCTAssertEqual(model.openItems?.selectedItem?.isNewRow, true)

        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "down", isCommand: true)))
        XCTAssertEqual(model.openItems?.selectedItem?.run, "a")

        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "down", isCommand: true)))
        XCTAssertEqual(order?.suffix(3), ["b", "a", "c"])
    }

    func testAListWithNoReorderJumpsToItsEnd() async throws {
        try await openOrderedList(reorder: "recents=false\\n")

        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "down", isCommand: true)))

        XCTAssertEqual(order, ["a", "b", "c"])
        XCTAssertEqual(model.openItems?.selectedItem?.run, "c")
        XCTAssertNil(model.openItems?.drag(of: "a"))
    }
}
