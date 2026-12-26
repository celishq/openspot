import XCTest
@testable import OpenspotCore

final class RowDragTests: XCTestCase {
    private let row = SpotTokens.listRow + SpotTokens.listRowGap
    private let head = SpotTokens.listSection + SpotTokens.listRowGap
    private let step = SpotTokens.menuRow + SpotTokens.menuRowGap

    private func drag(_ run: String, by lift: CGFloat) throws -> RowDrag<RowGroup.Line> {
        let items = ["a", "b", "c", "d"].map { SpotItem(title: $0, run: $0) }
        return try XCTUnwrap(RowGroup(.scrolling, items: items[...], sections: ["c": "Work"]).drag(of: run)).lifted(by: lift)
    }

    private func drag(from: Int, by lift: CGFloat, rows: Range<Int> = 0..<5) throws -> RowDrag<Int> {
        try XCTUnwrap(RowDrag(from: from, step: step, rows: rows)).lifted(by: lift)
    }

    func testARowDraggedPastOthersLandsAmongThemAndTheyGiveWay() throws {
        let drag = try drag("a", by: row)

        XCTAssertEqual(drag.move, RowMove(item: "a", place: .after("b")))
        XCTAssertEqual(drag.rest, row)
        XCTAssertEqual(drag.offset(of: .row("b")), -row)
        XCTAssertEqual(drag.offset(of: .row("c")), 0)
    }

    func testARowDraggedPastAHeadingJoinsItsGroup() throws {
        let drag = try drag("b", by: head)

        XCTAssertEqual(drag.move, RowMove(item: "b", place: .before("c")))
        XCTAssertEqual(drag.offset(of: .head("c")), -row)
    }

    func testAHeldRowIsDrawnFromItsOwnPlace() throws {
        XCTAssertEqual(try drag("b", by: 0).top, row)
        XCTAssertEqual(try drag("c", by: 0).top, 2 * row + head)
    }

    func testADragStaysInsideTheList() throws {
        XCTAssertEqual(try drag("b", by: -10 * row).rest, -row)
        XCTAssertEqual(try drag("a", by: 100 * row).move, RowMove(item: "a", place: .after("d")))
        XCTAssertNil(try drag("a", by: 1).move)
    }

    func testAnActionDraggedUpTwoStepsLandsTwoRowsHigherAndTheRowsItPassesGiveWayDown() throws {
        let drag = try drag(from: 3, by: -2 * step)

        XCTAssertEqual(drag.move?.to, 1)
        XCTAssertEqual((0..<5).map(drag.offset(of:)), [0, step, step, -2 * step, 0])
    }

    func testAnActionDraggedDownPastHalfAStepTakesTheNextPlace() throws {
        let drag = try drag(from: 1, by: 0.6 * step)

        XCTAssertEqual(drag.move?.to, 2)
        XCTAssertEqual(drag.offset(of: 2), -step)
        XCTAssertEqual(drag.offset(of: 3), 0)
    }

    func testAnActionLetGoLandsOnTheSlotOfItsNewPlace() throws {
        let drag = try drag(from: 3, by: -1.7 * step)

        XCTAssertEqual(drag.lift, -1.7 * step)
        XCTAssertEqual(drag.rest, -2 * step)
    }

    func testADragStaysInsideTheRowsThatMove() throws {
        let drag = try drag(from: 3, by: -10 * step, rows: 2..<5)

        XCTAssertEqual(drag.move?.to, 2)
        XCTAssertEqual(drag.offset(of: 3), -step)
        XCTAssertEqual(drag.offset(of: 1), 0)
    }

    func testARowOutsideTheRowsThatMoveStartsNoDrag() {
        XCTAssertNil(RowDrag(from: 0, step: step, rows: 2..<5))
        XCTAssertNil(RowDrag(from: 2, step: step, rows: nil))
    }
}
