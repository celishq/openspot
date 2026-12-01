import XCTest
@testable import OpenspotCore

final class MenuDragTests: XCTestCase {
    private let step = SpotTokens.menuRow + SpotTokens.menuRowGap

    func testARowDraggedUpTwoStepsLandsTwoRowsHigherAndTheRowsItPassesGiveWayDown() throws {
        let drag = try XCTUnwrap(MenuDrag(from: 3, lift: -2 * step, rows: 0..<5))

        XCTAssertEqual(drag.to, 1)
        XCTAssertEqual(drag.offset(of: 3), -2 * step)
        XCTAssertEqual(drag.offset(of: 1), step)
        XCTAssertEqual(drag.offset(of: 2), step)
        XCTAssertEqual(drag.offset(of: 0), 0)
        XCTAssertEqual(drag.offset(of: 4), 0)
    }

    func testARowDraggedDownPastHalfAStepTakesTheNextPlaceAndThatRowGivesWayUp() throws {
        let drag = try XCTUnwrap(MenuDrag(from: 1, lift: 0.6 * step, rows: 0..<5))

        XCTAssertEqual(drag.to, 2)
        XCTAssertEqual(drag.offset(of: 2), -step)
        XCTAssertEqual(drag.offset(of: 3), 0)
    }

    func testARowLetGoLandsOnTheSlotOfItsNewPlace() throws {
        let drag = try XCTUnwrap(MenuDrag(from: 3, lift: -1.7 * step, rows: 0..<5))

        XCTAssertEqual(drag.place, -1.7 * step)
        XCTAssertEqual(drag.slot, -2 * step)
    }

    func testADragStaysInsideTheRowsThatMove() throws {
        let drag = try XCTUnwrap(MenuDrag(from: 3, lift: -10 * step, rows: 2..<5))

        XCTAssertEqual(drag.to, 2)
        XCTAssertEqual(drag.offset(of: 3), -step)
        XCTAssertEqual(drag.offset(of: 1), 0)
    }

    func testARowOutsideTheRowsThatMoveStartsNoDrag() {
        XCTAssertNil(MenuDrag(from: 0, lift: step, rows: 2..<5))
        XCTAssertNil(MenuDrag(from: 2, lift: step, rows: nil))
    }
}
