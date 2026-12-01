import XCTest
@testable import OpenspotCore

final class ChopBarrelTests: XCTestCase {
    private func top(_ place: ChopBarrel.Place) -> CGFloat { place.center.y - place.side / 2 }
    private func bottom(_ place: ChopBarrel.Place) -> CGFloat { place.center.y + place.side / 2 }

    func testTheOwnerSitsAtTheFrontByDefaultAndIsTheBigChop() {
        let barrel = ChopBarrel(count: 4)
        let places = barrel.places(front: barrel.owner)

        XCTAssertEqual(barrel.owner, 3)
        XCTAssertEqual(places[3].center.y, barrel.height / 2, accuracy: 0.001)
        XCTAssertEqual(places[3].side, SpotTokens.chopTile, accuracy: 0.001)
        XCTAssertEqual(places[3].focus, 1, accuracy: 0.001)
        XCTAssertTrue(places[..<3].allSatisfy { $0.side < SpotTokens.chopTile && $0.focus == 0 })
    }

    func testOneAuthorIsOnlyTheBigChopInACardAsTallAsItWithItsPadding() {
        let barrel = ChopBarrel(count: 1)

        XCTAssertEqual(barrel.height, SpotTokens.chopTile + SpotTokens.chopGap * 2)
        XCTAssertEqual(barrel.places(front: 0).map(\.side), [SpotTokens.chopTile])
    }

    func testOlderRunsSitBelowTheFrontAndNewerAbove() {
        let barrel = ChopBarrel(count: 5)
        let places = barrel.places(front: 2)

        XCTAssertGreaterThan(places[1].center.y, places[2].center.y)
        XCTAssertGreaterThan(places[0].center.y, places[1].center.y)
        XCTAssertLessThan(places[3].center.y, places[2].center.y)
        XCTAssertLessThan(places[4].center.y, places[3].center.y)
    }

    func testTheNeighboursOfTheFrontAreLargerThanTheFarChopsAndNeverTouchIt() {
        let barrel = ChopBarrel(count: 12)
        let places = barrel.places(front: 6)

        XCTAssertGreaterThan(places[5].side, places[4].side + 10)
        XCTAssertGreaterThan(places[4].side, places[2].side)
        for (near, far) in [(6, 5), (6, 7)] {
            let gap = abs(places[near].center.y - places[far].center.y)
            XCTAssertGreaterThanOrEqual(gap, (places[near].side + places[far].side) / 2 + SpotTokens.chopBarrelMargin - 0.001)
        }
    }

    func testFarFromTheFrontTheGapsShrinkAndTheChopsShrink() {
        let barrel = ChopBarrel(count: 12)
        let places = barrel.places(front: 11)
        let gaps = (0..<9).map { places[$0].center.y - places[$0 + 1].center.y }

        XCTAssertTrue(zip(gaps, gaps.dropFirst()).allSatisfy { $0 < $1 }, "\(gaps)")
        XCTAssertTrue(zip(places, places.dropFirst()).allSatisfy { $0.side < $1.side })
    }

    func testTheFarthestChopOnEachSideTouchesTheEdgeOfTheCard() {
        for count in [3, 12] {
            let barrel = ChopBarrel(count: count)
            XCTAssertEqual(bottom(barrel.places(front: barrel.owner)[0]), barrel.height, accuracy: 0.001, "\(count) runs")
            XCTAssertEqual(top(barrel.places(front: 0)[count - 1]), 0, accuracy: 0.001, "\(count) runs")
        }
    }

    func testTwoRunsHoldTheNeighbourAtItsGapInsideTheCard() {
        let barrel = ChopBarrel(count: 2)
        let places = barrel.places(front: 1)

        XCTAssertEqual(places[0].center.y - places[1].center.y, (places[0].side + places[1].side) / 2 + SpotTokens.chopBarrelMargin, accuracy: 0.001)
        XCTAssertLessThanOrEqual(bottom(places[0]), barrel.height)
    }

    func testNoChopLeavesTheHeightOfTheCardWhileTheBarrelTurns() {
        for count in [2, 3, 12] {
            let barrel = ChopBarrel(count: count)
            for step in 0...(count - 1) * 20 {
                for place in barrel.places(front: Double(step) / 20) {
                    XCTAssertGreaterThanOrEqual(place.center.x - place.side / 2, 0)
                    XCTAssertGreaterThanOrEqual(top(place), -0.001)
                    XCTAssertLessThanOrEqual(bottom(place), barrel.height + 0.001)
                }
            }
        }
    }

    func testEachChopMovesLittleForALittleTurn() {
        let barrel = ChopBarrel(count: 12)
        for step in 0..<(11 * 50) {
            let one = barrel.places(front: Double(step) / 50)
            let next = barrel.places(front: Double(step + 1) / 50)
            for (a, b) in zip(one, next) {
                XCTAssertLessThan(abs(a.center.y - b.center.y), 6, "at \(Double(step) / 50)")
            }
        }
    }

    func testTheRimCurvesLeftAwayFromTheFront() {
        let barrel = ChopBarrel(count: 6)
        let places = barrel.places(front: 5)

        XCTAssertTrue(zip(places, places.dropFirst()).allSatisfy { $0.center.x < $1.center.x })
    }

    func testADragDownBringsOlderRunsToTheFrontAndThePullPastTheEndGivesWay() {
        let barrel = ChopBarrel(count: 4)

        XCTAssertLessThan(barrel.front(from: 3, dragged: SpotTokens.chopBarrelStep), 3)
        XCTAssertEqual(barrel.nearest(to: barrel.front(from: 3, dragged: SpotTokens.chopBarrelStep * 2)), 1)
        XCTAssertGreaterThan(barrel.front(from: 3, dragged: -SpotTokens.chopBarrelStep), 3)
        XCTAssertLessThan(barrel.front(from: 3, dragged: -SpotTokens.chopBarrelStep), 3.5)
        XCTAssertEqual(barrel.nearest(to: barrel.front(from: 3, dragged: -SpotTokens.chopBarrelStep * 3)), 3)
        XCTAssertEqual(barrel.nearest(to: barrel.front(from: 0, dragged: SpotTokens.chopBarrelStep * 3)), 0)
    }
}
