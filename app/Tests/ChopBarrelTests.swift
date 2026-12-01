import XCTest
@testable import OpenspotCore

final class ChopBarrelTests: XCTestCase {
    func testTheOwnerSitsAtTheFrontByDefaultAndIsTheBigChop() {
        let barrel = ChopBarrel(count: 4)
        let places = barrel.places(front: barrel.owner)

        XCTAssertEqual(barrel.owner, 3)
        XCTAssertEqual(places[3].center.y, barrel.height / 2, accuracy: 0.001)
        XCTAssertEqual(places[3].side, SpotTokens.chopTile, accuracy: 0.001)
        XCTAssertEqual(places[3].focus, 1, accuracy: 0.001)
        XCTAssertTrue(places[..<3].allSatisfy { $0.side < SpotTokens.chopTile && $0.focus == 0 })
    }

    func testTheCardIsAsTallAsTheFrontChopWithItsPaddingHoweverManyRunsThereAre() {
        for count in [1, 2, 12] {
            XCTAssertEqual(ChopBarrel(count: count).height, SpotTokens.chopTile + SpotTokens.chopGap * 2)
        }
    }

    func testOlderRunsSitBelowTheFrontAndNewerAbove() {
        let barrel = ChopBarrel(count: 5)
        let places = barrel.places(front: 2)

        XCTAssertGreaterThan(places[1].center.y, places[2].center.y)
        XCTAssertGreaterThan(places[0].center.y, places[1].center.y)
        XCTAssertLessThan(places[3].center.y, places[2].center.y)
        XCTAssertLessThan(places[4].center.y, places[3].center.y)
    }

    func testTheNeighboursAreLargerThanTheFarChopsAndNoTwoNearTheFrontTouch() {
        let barrel = ChopBarrel(count: 12)
        let places = barrel.places(front: 6)

        XCTAssertGreaterThan(places[5].side, places[4].side + 10)
        XCTAssertGreaterThan(places[4].side, places[2].side)
        for (one, other) in [(6, 5), (6, 7), (5, 4), (7, 8)] {
            let gap = abs(places[one].center.y - places[other].center.y)
            XCTAssertGreaterThanOrEqual(gap, (places[one].side + places[other].side) / 2 + SpotTokens.chopBarrelMargin - 0.001)
        }
    }

    func testFarFromTheFrontTheGapsShrinkTheChopsShrinkAndThenFadeOut() {
        let barrel = ChopBarrel(count: 12)
        let places = barrel.places(front: 11)
        let gaps = (0..<10).map { places[$0].center.y - places[$0 + 1].center.y }

        XCTAssertTrue(zip(gaps, gaps.dropFirst()).allSatisfy { $0 < $1 }, "\(gaps)")
        XCTAssertTrue(zip(places, places.dropFirst()).allSatisfy { $0.side < $1.side })
        XCTAssertEqual(places[11 - Int(SpotTokens.chopBarrelFadeStart)].opacity, 1)
        XCTAssertEqual(places[0].opacity, 0)
        XCTAssertTrue(places.allSatisfy { $0.opacity == 0 || abs($0.center.y - barrel.height / 2) + $0.side / 2 <= barrel.reach })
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

    func testTheRimCurvesLeftAwayFromTheFrontAndStaysRightOfTheCardEdge() {
        let barrel = ChopBarrel(count: 12)
        let places = barrel.places(front: 11).filter { $0.opacity > 0 }

        XCTAssertTrue(zip(places, places.dropFirst()).allSatisfy { $0.center.x < $1.center.x })
        XCTAssertTrue(places.allSatisfy { $0.center.x - $0.side / 2 >= 0 })
    }
}
