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

    func testTheClipFollowsTheBowAndMeetsBothEnds() {
        let home = CGRect(x: 0, y: 0, width: 100, height: 50)
        let pane = CGRect(x: 400, y: 20, width: 60, height: 30)
        XCTAssertEqual(arc.clip(from: home, to: pane, at: 0), home)
        XCTAssertEqual(arc.clip(from: home, to: pane, at: 1), pane)
        let half = arc.clip(from: home, to: pane, at: 0.5)
        XCTAssertEqual(half.minX, 200, accuracy: 0.001)
        XCTAssertEqual(half.minY, 10 + 400 * MotionTokens.dockBend / 2, accuracy: 0.001)
        XCTAssertEqual(half.width, 80, accuracy: 0.001)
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
}
