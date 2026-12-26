import XCTest
@testable import OpenspotCore

final class RowDragTests: XCTestCase {
    private let row = SpotTokens.listRow + SpotTokens.listRowGap
    private let head = SpotTokens.listSection + SpotTokens.listRowGap

    private func drag(_ run: String, by lift: CGFloat) throws -> RowDrag {
        let items = ["a", "b", "c", "d"].map { SpotItem(title: $0, run: $0) }
        return try XCTUnwrap(RowDrag(run: run, rows: RowGroup(.scrolling, items: items[...], sections: ["c": "Work"]))).lifted(by: lift)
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
}
