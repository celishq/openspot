import XCTest
@testable import OpenspotCore

final class DockArcTests: XCTestCase {
    private let arc = DockArc(from: CGSize(width: -400, height: 0))

    func testTheArcStartsAtHomeAndEndsInThePane() {
        XCTAssertEqual(arc.offset(at: 0), CGSize(width: -400, height: 0))
        XCTAssertEqual(arc.offset(at: 1), .zero)
    }

    func testHalfwayTheArcBowsDownByHalfItsBendOfTheTravel() {
        let half = arc.offset(at: 0.5)
        XCTAssertEqual(half.width, -200, accuracy: 0.001)
        XCTAssertEqual(half.height, 400 * MotionTokens.dockBend / 2, accuracy: 0.001)
    }

    func testAnUpwardTravelStillBowsDown() {
        let up = DockArc(from: CGSize(width: 0, height: 400))
        XCTAssertEqual(up.offset(at: 0.5).height, 200 + 400 * MotionTokens.dockBend / 2, accuracy: 0.001)
        XCTAssertEqual(up.offset(at: 0.5).width, 0, accuracy: 0.001)
    }

    func testNoTravelMakesNoBow() {
        let still = DockArc(from: .zero)
        XCTAssertEqual(still.offset(at: 0.5), .zero)
    }

    func testTheFlightIntoThePaneStartsAtFullSizeAtHomeAndEndsWhereThePanelIsLaidOut() {
        let origin = CGPoint(x: 500, y: 100)
        let poses = arc.flight(from: 0, to: 1, scale: 0.5, origin: origin)
        let corner = CGPoint(x: 500 + 0.5 * 10, y: 100 + 0.5 * 20)

        XCTAssertEqual(poses.count, DockArc.steps + 1)
        XCTAssertEqual(corner.applying(poses[0]).x, 500 - 400 + 10, accuracy: 0.001)
        XCTAssertEqual(corner.applying(poses[0]).y, 100 + 20, accuracy: 0.001)
        XCTAssertEqual(poses.last, .identity)
    }

    func testTheFlightHomeStartsInThePaneAndEndsWhereThePanelIsLaidOut() {
        let origin = CGPoint(x: 500, y: 100)
        let poses = arc.flight(from: 1, to: 0, scale: 0.5, origin: origin)
        let corner = CGPoint(x: 500 - 400 + 10, y: 100 + 20)

        XCTAssertEqual(corner.applying(poses[0]).x, 500 + 0.5 * 10, accuracy: 0.001)
        XCTAssertEqual(corner.applying(poses[0]).y, 100 + 0.5 * 20, accuracy: 0.001)
        XCTAssertEqual(poses.last, .identity)
    }
}
