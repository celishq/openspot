import XCTest
@testable import OpenspotCore

final class DockFlightTests: XCTestCase {
    private let pane = DockFrame(frame: CGRect(x: 900, y: 200, width: 200, height: 300), scale: 0.5)
    private let rest = CGRect(x: 500, y: 300, width: 100, height: 200)

    func testTheFlightIntoThePaneStartsWhereThePanelIsLaidOutAtHomeAndEndsInThePane() {
        let origin = CGPoint(x: 500, y: 100)
        let poses = DockFlight(isOpen: true, at: 0, from: rest, toward: pane).poses(origin: origin)
        let point = CGPoint(x: 500 + 10, y: 100 + 20)

        XCTAssertEqual(poses.count, DockArc.steps + 1)
        XCTAssertEqual(poses[0], .identity)
        XCTAssertEqual(point.applying(poses.last ?? .identity).x, 500 + 400 + 0.5 * 10, accuracy: 0.001)
        XCTAssertEqual(point.applying(poses.last ?? .identity).y, 100 + 0.5 * 20, accuracy: 0.001)
    }

    func testTheFlightHomeStartsInThePaneAndEndsWhereThePanelIsLaidOut() {
        let origin = CGPoint(x: 500, y: 100)
        let poses = DockFlight(isOpen: false, at: 0, from: rest, toward: pane).poses(origin: origin)
        let point = CGPoint(x: 500 + 10, y: 100 + 20)

        XCTAssertEqual(point.applying(poses[0]).x, 500 + 400 + 0.5 * 10, accuracy: 0.001)
        XCTAssertEqual(point.applying(poses[0]).y, 100 + 0.5 * 20, accuracy: 0.001)
        XCTAssertEqual(poses.last, .identity)
    }
}
