import XCTest
@testable import OpenspotCore

final class DockFlightTests: XCTestCase {
    private let pane = DockFrame(frame: CGRect(x: 900, y: 200, width: 200, height: 300), scale: 0.5)
    private let home = CGSize(width: -400, height: 0)

    func testTheFlightIntoThePaneStartsAtFullSizeAtHomeAndEndsWhereThePanelIsLaidOut() {
        let origin = CGPoint(x: 500, y: 100)
        let poses = DockFlight(isOpen: true, at: 0, toward: pane, home: home).poses(origin: origin)
        let corner = CGPoint(x: 500 + 0.5 * 10, y: 100 + 0.5 * 20)

        XCTAssertEqual(poses.count, DockArc.steps + 1)
        XCTAssertEqual(corner.applying(poses[0]).x, 500 - 400 + 10, accuracy: 0.001)
        XCTAssertEqual(corner.applying(poses[0]).y, 100 + 20, accuracy: 0.001)
        XCTAssertEqual(poses.last, .identity)
    }

    func testTheFlightHomeStartsInThePaneAndEndsWhereThePanelIsLaidOut() {
        let origin = CGPoint(x: 500, y: 100)
        let poses = DockFlight(isOpen: false, at: 0, toward: pane, home: home).poses(origin: origin)
        let corner = CGPoint(x: 500 - 400 + 10, y: 100 + 20)

        XCTAssertEqual(corner.applying(poses[0]).x, 500 + 0.5 * 10, accuracy: 0.001)
        XCTAssertEqual(corner.applying(poses[0]).y, 100 + 0.5 * 20, accuracy: 0.001)
        XCTAssertEqual(poses.last, .identity)
    }

    func testTheFlightRunsItsWholeTimeFromItsStart() {
        let flight = DockFlight(isOpen: true, at: 10, toward: pane, home: home)

        XCTAssertEqual(flight.duration, MotionTokens.dock)
        XCTAssertEqual(flight.progress(at: 10), 0)
        XCTAssertEqual(flight.progress(at: 10 + MotionTokens.dock / 2), DockTiming.progress(at: 0.5), accuracy: 0.0001)
        XCTAssertEqual(flight.progress(at: 10 + MotionTokens.dock), 1)
    }

    func testAFlightThatTurnsBackStartsWhereThePanelIsAndTakesOnlyTheWayBack() {
        let open = DockFlight(isOpen: true, at: 10, toward: pane, home: home)
        let turn = 10 + MotionTokens.dock / 4
        let back = DockFlight(isOpen: false, at: turn, toward: pane, home: home, after: open)

        XCTAssertEqual(back.from, open.progress(at: turn), accuracy: 0.0001)
        XCTAssertEqual(back.duration, MotionTokens.dock * open.progress(at: turn), accuracy: 0.0001)
        XCTAssertEqual(back.place(at: back.from), open.place(at: open.progress(at: turn)))
    }

    func testAPaneThatMovesMidFlightBendsTheFlightFromWhereThePanelIs() {
        var flight = DockFlight(isOpen: true, at: 10, toward: pane, home: home)
        let moved = DockFrame(frame: pane.frame.offsetBy(dx: 60, dy: -40), scale: 0.6)
        let now = 10 + MotionTokens.dock / 3
        let before = flight.place(at: flight.progress(at: now))

        flight.retarget(toward: moved, home: CGSize(width: -460, height: -40), at: now)

        XCTAssertEqual(flight.place(at: flight.progress(at: now)).offset.width, before.offset.width, accuracy: 0.001)
        XCTAssertEqual(flight.place(at: flight.progress(at: now)).offset.height, before.offset.height, accuracy: 0.001)
        XCTAssertEqual(flight.place(at: flight.progress(at: now)).scale, before.scale, accuracy: 0.001)
        XCTAssertEqual(flight.place(at: 1), DockPose(offset: CGSize(width: 960, height: -460), scale: 0.6))
    }

    func testOnlyTheLatestShapeOfAFlightLandsIt() {
        var flight = DockFlight(isOpen: true, at: 10, toward: pane, home: home)
        let first = flight.take

        flight.retarget(toward: pane, home: home, at: 10.1)

        XCTAssertNotEqual(flight.take, first)
    }

    func testAFlightThatTurnsBackAfterItsPaneMovedStartsFromTheBentPlace() {
        var open = DockFlight(isOpen: true, at: 10, toward: pane, home: home)
        let moved = DockFrame(frame: pane.frame.offsetBy(dx: 60, dy: -40), scale: 0.6)
        open.retarget(toward: moved, home: CGSize(width: -460, height: -40), at: 10.05)
        let turn = 10.12

        let back = DockFlight(isOpen: false, at: turn, toward: moved, home: CGSize(width: -460, height: -40), after: open)

        XCTAssertEqual(back.place(at: back.from).offset.width, open.place(at: open.progress(at: turn)).offset.width, accuracy: 0.001)
        XCTAssertEqual(back.place(at: back.from).offset.height, open.place(at: open.progress(at: turn)).offset.height, accuracy: 0.001)
        XCTAssertEqual(back.place(at: 0), DockPose(offset: CGSize(width: 500, height: -500), scale: 1))
    }
}
