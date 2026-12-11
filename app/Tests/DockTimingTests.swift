import XCTest
@testable import OpenspotCore

final class DockTimingTests: XCTestCase {
    func testTheFlightIsAtItsEndsAtTheStartAndTheEndOfItsTime() {
        XCTAssertEqual(DockTiming.progress(at: 0), 0, accuracy: 0.0001)
        XCTAssertEqual(DockTiming.progress(at: 1), 1, accuracy: 0.0001)
    }

    func testTheFlightStartsFast() {
        XCTAssertGreaterThan(DockTiming.progress(at: 0.1), 0.3)
    }

    func testTheFlightNeverTurnsBack() {
        let points = stride(from: 0.0, through: 1.0, by: 0.05).map(DockTiming.progress(at:))
        XCTAssertEqual(points, points.sorted())
    }

    func testATimeOutsideTheFlightHoldsItsEnd() {
        XCTAssertEqual(DockTiming.progress(at: -1), 0)
        XCTAssertEqual(DockTiming.progress(at: 2), 1)
    }
}
