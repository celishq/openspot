import XCTest
@testable import OpenspotCore

final class PanelFrameTests: XCTestCase {
    private let main = ScreenPlace.Screen(frame: CGRect(x: 0, y: 0, width: 1496, height: 967), area: CGRect(x: 0, y: 86, width: 1496, height: 852))
    private let frame = CGRect(x: 100, y: 200, width: 640, height: 400)
    private let sheet = CGRect(x: -50, y: -30, width: 200, height: 100)
    private let reached = CGRect(x: 50, y: 200, width: 690, height: 430)
    private let size = CGSize(width: 800, height: 500)
    private let laidOut = CGRect(x: 20, y: 100, width: 800, height: 500)
    private let pointer = CGPoint(x: 10, y: 10)
    private let kept = CGPoint(x: 748, y: 800)

    func testAReachGrowsTheFrameOverTheRectAndAnUnreachReturnsToTheRest() {
        var panel = PanelFrame()

        XCTAssertEqual(panel.reach(sheet, frame: frame), PanelFrame.Change(frame: reached, offset: CGPoint(x: 50, y: 30)))
        XCTAssertEqual(panel.contentFrame(in: reached, offset: CGPoint(x: 50, y: 30), size: frame.size), frame)
        XCTAssertEqual(panel.reach(nil, frame: reached), PanelFrame.Change(frame: frame, offset: .zero))
        XCTAssertNil(panel.reach(nil, frame: frame))
    }

    func testALayOutCentresTheNewSizeUnderTheTopOfTheRest() {
        var panel = PanelFrame()

        XCTAssertEqual(panel.layOut(size: size, frame: frame), PanelFrame.Change(frame: laidOut, offset: .zero))
        XCTAssertNil(panel.reachAgain(in: laidOut))
    }

    func testALayOutOfAReachedPanelReachesAgainFromTheNewRest() {
        var panel = PanelFrame()
        _ = panel.reach(sheet, frame: frame)

        XCTAssertEqual(panel.layOut(size: size, frame: reached), PanelFrame.Change(frame: laidOut, offset: .zero))
        XCTAssertEqual(panel.reachAgain(in: laidOut), PanelFrame.Change(frame: CGRect(x: -30, y: 100, width: 850, height: 530), offset: CGPoint(x: 50, y: 30)))
    }

    func testAMovedWindowKeepsItsTop() {
        var panel = PanelFrame()
        panel.placed(at: frame.origin)

        XCTAssertFalse(panel.move(to: frame.origin))
        XCTAssertTrue(panel.move(to: CGPoint(x: 110, y: 180)))
        XCTAssertEqual(panel.top(in: CGRect(x: 110, y: 180, width: 640, height: 400)), CGPoint(x: 430, y: 580))
    }

    func testAMovedReachedWindowKeepsTheTopOfItsRest() {
        var panel = PanelFrame()
        _ = panel.reach(sheet, frame: frame)
        panel.placed(at: reached.origin)

        XCTAssertTrue(panel.move(to: CGPoint(x: 60, y: 180)))
        XCTAssertEqual(panel.top(in: CGRect(x: 60, y: 180, width: 690, height: 430)), CGPoint(x: 430, y: 580))
    }

    func testAWindowPlacedOverAnAppGoesToItsKeptTop() {
        var panel = PanelFrame(keptTop: kept)

        XCTAssertEqual(panel.place(window: nil, frame: frame, screens: [main], pointer: pointer), PanelFrame.Change(origin: CGPoint(x: 428, y: 400)))
    }

    func testARightSheetHasRoomWhenItFitsOnTheRightOrNotOnTheLeft() {
        let panel = PanelFrame()
        let frame = CGRect(x: 100, y: 0, width: 640, height: 400)
        let area = CGRect(x: 0, y: 0, width: 1000, height: 800)
        let middle = CGRect(x: 500, y: 0, width: 100, height: 100)

        XCTAssertTrue(panel.hasRoomRight(of: middle, for: 300, frame: frame, area: area))
        XCTAssertFalse(panel.hasRoomRight(of: middle, for: 301, frame: frame, area: area))
        XCTAssertTrue(panel.hasRoomRight(of: CGRect(x: 50, y: 0, width: 850, height: 100), for: 200, frame: frame, area: area))
        XCTAssertTrue(panel.hasRoomRight(of: middle, for: 301, frame: frame, area: nil))
    }

    func testAnOpenedPanelReachesTheFootOfTheScreenUnderAStillTopAndKeepsThatRoom() {
        var panel = PanelFrame()
        let opened = CGRect(x: 100, y: 86 - SpotTokens.halo, width: 640, height: 514 + SpotTokens.halo)

        XCTAssertEqual(panel.reachDown(frame: frame, screens: [main]), PanelFrame.Change(frame: opened, offset: .zero))
        XCTAssertEqual(panel.roomBelow, 114 + SpotTokens.halo)
        XCTAssertNil(panel.reachDown(frame: opened, screens: [main]))
        XCTAssertEqual(panel.contentFrame(in: opened, offset: .zero, size: frame.size), frame)
        XCTAssertEqual(panel.top(in: opened), CGPoint(x: 420, y: 600))
        XCTAssertEqual(panel.layOut(size: size, frame: opened)?.frame?.maxY, 600)
    }

    func testAnOpenedPanelIsPlacedWhereAPlainOneIs() throws {
        var plain = PanelFrame()
        let origin = try XCTUnwrap(plain.place(window: nil, frame: frame, screens: [main], pointer: pointer)?.origin)
        var panel = PanelFrame()
        let opened = try XCTUnwrap(panel.reachDown(frame: frame, screens: [main])?.frame)

        let placed = try XCTUnwrap(panel.place(window: nil, frame: opened, screens: [main], pointer: pointer)?.origin)

        XCTAssertEqual(placed, CGPoint(x: origin.x, y: origin.y - panel.roomBelow))
    }
}
