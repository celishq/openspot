import XCTest
@testable import OpenspotCore

final class PanelDragTests: XCTestCase {
    private let main = ScreenPlace.Screen(frame: CGRect(x: 0, y: 0, width: 1496, height: 967), area: CGRect(x: 0, y: 86, width: 1496, height: 852))
    private let left = ScreenPlace.Screen(frame: CGRect(x: -2560, y: -288, width: 2560, height: 1440), area: CGRect(x: -2560, y: -288, width: 2560, height: 1410))
    private let frame = CGRect(x: 100, y: 100, width: 640, height: 720)
    private let anchor = CGPoint(x: 320, y: 600)
    private let pointer = CGPoint(x: 400, y: 650)
    private let centred = CGPoint(x: 428, y: -88)

    private var drag: PanelDrag {
        PanelDrag(screens: [main, left], frame: frame, anchor: anchor, pointer: pointer)
    }

    private func pointer(for origin: CGPoint) -> CGPoint {
        CGPoint(x: origin.x + pointer.x - frame.minX, y: origin.y + pointer.y - frame.minY)
    }

    func testADragShowsNoGuidesBeforeItsFirstMove() {
        XCTAssertNil(drag.guides)
    }

    func testAwayFromTheGuidesThePanelFollowsThePointerAndRidesNone() {
        var drag = drag

        XCTAssertEqual(drag.move(to: CGPoint(x: 500, y: 700)), CGPoint(x: 200, y: 150))
        XCTAssertEqual(drag.guides, PanelDrag.Guides(area: main.area, ridesVertical: false, ridesHorizontal: false))
    }

    func testNearTheVerticalGuideThePanelSnapsOntoIt() {
        var drag = drag
        let near = CGPoint(x: centred.x + SpotTokens.panelGuideSnap, y: 150)

        XCTAssertEqual(drag.move(to: pointer(for: near)), CGPoint(x: centred.x, y: 150))
        XCTAssertEqual(drag.guides?.ridesVertical, true)
        XCTAssertEqual(drag.guides?.ridesHorizontal, false)
    }

    func testJustOutsideTheSnapDistanceThePanelStaysFree() {
        var drag = drag
        let out = CGPoint(x: centred.x - SpotTokens.panelGuideSnap - 1, y: 150)

        XCTAssertEqual(drag.move(to: pointer(for: out)), out)
        XCTAssertEqual(drag.guides?.ridesVertical, false)
    }

    func testOnTheVerticalGuideThePanelKeepsItsLineWhileThePointerStaysInTheRail() {
        var drag = drag
        _ = drag.move(to: pointer(for: CGPoint(x: centred.x, y: 150)))
        let aside = CGPoint(x: centred.x + SpotTokens.panelGuideRail, y: 30)

        XCTAssertGreaterThan(SpotTokens.panelGuideRail, SpotTokens.panelGuideSnap)
        XCTAssertEqual(drag.move(to: pointer(for: aside)), CGPoint(x: centred.x, y: 30))
        XCTAssertEqual(drag.guides?.ridesVertical, true)
    }

    func testPastTheRailThePanelLeavesTheGuideAndFollowsThePointer() {
        var drag = drag
        _ = drag.move(to: pointer(for: CGPoint(x: centred.x, y: 150)))
        let out = CGPoint(x: centred.x + SpotTokens.panelGuideRail + 1, y: 30)

        XCTAssertEqual(drag.move(to: pointer(for: out)), out)
        XCTAssertEqual(drag.guides?.ridesVertical, false)
    }

    func testAPanelThatLeftTheRailSnapsAgainOnlyWithinTheSnapDistance() {
        var drag = drag
        _ = drag.move(to: pointer(for: CGPoint(x: centred.x, y: 150)))
        _ = drag.move(to: pointer(for: CGPoint(x: centred.x + SpotTokens.panelGuideRail + 1, y: 150)))
        let back = CGPoint(x: centred.x + SpotTokens.panelGuideRail - 1, y: 150)

        XCTAssertEqual(drag.move(to: pointer(for: back)), back)
    }

    func testTheHorizontalGuideHoldsTheAnchorAtTheMiddleOfTheScreenArea() {
        var drag = drag
        let near = CGPoint(x: 200, y: centred.y - SpotTokens.panelGuideSnap)

        XCTAssertEqual(drag.move(to: pointer(for: near)), CGPoint(x: 200, y: centred.y))
        XCTAssertEqual(drag.guides, PanelDrag.Guides(area: main.area, ridesVertical: false, ridesHorizontal: true))
        XCTAssertEqual(drag.move(to: pointer(for: CGPoint(x: 900, y: centred.y + SpotTokens.panelGuideRail))), CGPoint(x: 900, y: centred.y))
    }

    func testAtTheCrossingThePanelRidesBothGuides() {
        var drag = drag
        let near = CGPoint(x: centred.x - 3, y: centred.y + 3)

        XCTAssertEqual(drag.move(to: pointer(for: near)), centred)
        XCTAssertEqual(drag.guides, PanelDrag.Guides(area: main.area, ridesVertical: true, ridesHorizontal: true))
    }

    func testThePanelOnTheVerticalGuideLiesWhereAPanelThatWasNeverMovedLies() throws {
        var drag = drag
        let home = try XCTUnwrap(ScreenPlace(screens: [main, left]).origin(of: frame.size, window: nil, pointer: pointer))

        XCTAssertEqual(drag.move(to: pointer(for: CGPoint(x: home.x + 2, y: home.y))).x, home.x)
    }

    func testOnAnotherScreenThePanelSnapsToTheGuidesOfThatScreen() {
        var drag = drag
        _ = drag.move(to: pointer(for: CGPoint(x: centred.x, y: 150)))
        let other = CGPoint(x: left.area.midX - anchor.x, y: 150)

        XCTAssertEqual(drag.move(to: pointer(for: CGPoint(x: other.x + 5, y: 150))), other)
        XCTAssertEqual(drag.guides, PanelDrag.Guides(area: left.area, ridesVertical: true, ridesHorizontal: false))
    }

    func testOffEveryScreenThePanelFollowsThePointerWithNoGuides() {
        var drag = drag
        let off = CGPoint(x: 5000, y: 5000)

        XCTAssertEqual(drag.move(to: pointer(for: off)), off)
        XCTAssertNil(drag.guides)
    }
}
