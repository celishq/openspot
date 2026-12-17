import XCTest
@testable import OpenspotCore

final class ChopLeanTests: XCTestCase {
    func testTheLeanIsNoneAtTheMiddleAndWholeAtAndPastAnEdge() {
        XCTAssertEqual(CGPoint.lean(toward: CGPoint(x: 50, y: 50), side: 100), .zero)
        XCTAssertEqual(CGPoint.lean(toward: CGPoint(x: 75, y: 0), side: 100), CGPoint(x: 0.5, y: -1))
        XCTAssertEqual(CGPoint.lean(toward: CGPoint(x: 400, y: -30), side: 100), CGPoint(x: 1, y: -1))
    }
}
