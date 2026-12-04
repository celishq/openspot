import XCTest
@testable import OpenspotCore

final class WindowDragTests: XCTestCase {
    private let main = ScreenPlace.Screen(frame: CGRect(x: 0, y: 0, width: 1496, height: 967), area: CGRect(x: 0, y: 86, width: 1496, height: 852))
    private let left = ScreenPlace.Screen(frame: CGRect(x: -2560, y: -288, width: 2560, height: 1440), area: CGRect(x: -2560, y: -288, width: 2560, height: 1410))
    private let frame = CGRect(x: 100, y: 100, width: 640, height: 720)
    private let anchor = CGPoint(x: 320, y: 600)
    private let pointer = CGPoint(x: 400, y: 650)
    private let centred = CGPoint(x: 428, y: -88)

    private var drag: WindowDrag {
        WindowDrag(screens: [main, left], frame: frame, anchor: anchor, pointer: pointer)
    }

    private func pointer(for origin: CGPoint) -> CGPoint {
        CGPoint(x: origin.x + pointer.x - frame.minX, y: origin.y + pointer.y - frame.minY)
    }

    func testTheHeightOfThePanelNeverSnaps() {
        var drag = drag

        XCTAssertEqual(drag.move(to: pointer(for: CGPoint(x: centred.x, y: centred.y + 1))), CGPoint(x: centred.x, y: centred.y + 1))
    }

    func testTheGuidesStandAGapOutsideTheTwoSidesOfTheGrid() {
        XCTAssertEqual(SpotTokens.windowGuideReach, SpotTokens.panelWidth / 2 + SpotTokens.windowGuideGap)
    }

    func testADragShowsNoGuidesBeforeItsFirstMove() {
        XCTAssertNil(drag.guides)
    }

    func testAwayFromTheGuidesThePanelFollowsThePointerAndRidesNone() {
        var drag = drag

        XCTAssertEqual(drag.move(to: CGPoint(x: 500, y: 700)), CGPoint(x: 200, y: 150))
        XCTAssertEqual(drag.guides, WindowDrag.Guides(area: main.area, isRidden: false))
    }

    func testNearTheMiddleOfTheScreenThePanelSnapsBetweenItsGuides() {
        var drag = drag
        let near = CGPoint(x: centred.x + SpotTokens.windowGuideSnap, y: 150)

        XCTAssertEqual(drag.move(to: pointer(for: near)), CGPoint(x: centred.x, y: 150))
        XCTAssertEqual(drag.guides?.isRidden, true)
    }

    func testJustOutsideTheSnapDistanceThePanelStaysFree() {
        var drag = drag
        let out = CGPoint(x: centred.x - SpotTokens.windowGuideSnap - 1, y: 150)

        XCTAssertEqual(drag.move(to: pointer(for: out)), out)
        XCTAssertEqual(drag.guides?.isRidden, false)
    }

    func testBetweenItsGuidesThePanelKeepsItsLineWhileThePointerStaysInTheRail() {
        var drag = drag
        _ = drag.move(to: pointer(for: CGPoint(x: centred.x, y: 150)))
        let aside = CGPoint(x: centred.x + SpotTokens.windowGuideRail, y: 30)

        XCTAssertGreaterThan(SpotTokens.windowGuideRail, SpotTokens.windowGuideSnap)
        XCTAssertEqual(drag.move(to: pointer(for: aside)), CGPoint(x: centred.x, y: 30))
        XCTAssertEqual(drag.guides?.isRidden, true)
    }

    func testPastTheRailThePanelLeavesItsGuidesAndFollowsThePointer() {
        var drag = drag
        _ = drag.move(to: pointer(for: CGPoint(x: centred.x, y: 150)))
        let out = CGPoint(x: centred.x + SpotTokens.windowGuideRail + 1, y: 30)

        XCTAssertEqual(drag.move(to: pointer(for: out)), out)
        XCTAssertEqual(drag.guides?.isRidden, false)
    }

    func testAPanelThatLeftTheRailSnapsAgainOnlyWithinTheSnapDistance() {
        var drag = drag
        _ = drag.move(to: pointer(for: CGPoint(x: centred.x, y: 150)))
        _ = drag.move(to: pointer(for: CGPoint(x: centred.x + SpotTokens.windowGuideRail + 1, y: 150)))
        let back = CGPoint(x: centred.x + SpotTokens.windowGuideRail - 1, y: 150)

        XCTAssertEqual(drag.move(to: pointer(for: back)), back)
    }

    func testThePanelBetweenItsGuidesLiesWhereAPanelThatWasNeverMovedLies() throws {
        var drag = drag
        let home = try XCTUnwrap(ScreenPlace(screens: [main, left]).origin(of: frame.size, window: nil, pointer: pointer))

        XCTAssertEqual(drag.move(to: pointer(for: CGPoint(x: home.x + 2, y: home.y))).x, home.x)
    }

    func testOnAnotherScreenThePanelSnapsToTheGuidesOfThatScreen() {
        var drag = drag
        _ = drag.move(to: pointer(for: CGPoint(x: centred.x, y: 150)))
        let other = CGPoint(x: left.area.midX - anchor.x, y: 150)

        XCTAssertEqual(drag.move(to: pointer(for: CGPoint(x: other.x + 5, y: 150))), other)
        XCTAssertEqual(drag.guides, WindowDrag.Guides(area: left.area, isRidden: true))
    }

    func testOffEveryScreenThePanelFollowsThePointerWithNoGuides() {
        var drag = drag
        let off = CGPoint(x: 5000, y: 5000)

        XCTAssertEqual(drag.move(to: pointer(for: off)), off)
        XCTAssertNil(drag.guides)
    }
}
