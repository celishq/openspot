import XCTest
@testable import OpenspotCore

final class ChopBarrelTests: XCTestCase {
    func testTheOwnerSitsAtTheFrontByDefaultAndIsTheBigChop() {
        let barrel = ChopBarrel(count: 4)
        let places = barrel.places(front: barrel.owner)

        XCTAssertEqual(barrel.owner, 3)
        XCTAssertEqual(places[3].center, CGPoint(x: SpotTokens.chopGap + SpotTokens.chopTile / 2, y: barrel.height / 2))
        XCTAssertEqual(places[3].side, SpotTokens.chopTile, accuracy: 0.001)
        XCTAssertEqual(places[3].focus, 1, accuracy: 0.001)
        XCTAssertTrue(places[..<3].allSatisfy { $0.side == SpotTokens.chopBarrelSide && $0.focus == 0 })
    }

    func testTheCardHasOneHeightHoweverManyRunsThereAre() {
        let lane = SpotTokens.chopBarrelLanePad + SpotTokens.chopBarrelSide + SpotTokens.chopBarrelLaneGap
        for count in [1, 2, 12] {
            XCTAssertEqual(ChopBarrel(count: count).height, lane * 2 + SpotTokens.chopBarrelLinesHeight)
        }
        XCTAssertGreaterThanOrEqual(ChopBarrel(count: 1).height, SpotTokens.chopTile + SpotTokens.chopGap * 2)
    }

    func testOlderRunsLineTheBottomLaneAndNewerTheTopLane() {
        let barrel = ChopBarrel(count: 7)
        let places = barrel.places(front: 3)
        let lane = SpotTokens.chopBarrelLanePad + SpotTokens.chopBarrelSide / 2

        XCTAssertTrue(places[..<3].allSatisfy { abs($0.center.y - (barrel.height - lane)) < 0.001 })
        XCTAssertTrue(places[4...].allSatisfy { abs($0.center.y - lane) < 0.001 })
        XCTAssertTrue(zip(places[..<3], places[1..<3]).allSatisfy { $0.center.x > $1.center.x })
        XCTAssertTrue(zip(places[4...], places[5...]).allSatisfy { $0.center.x < $1.center.x })
    }

    func testTheLaneChopsOverlapMoreTheFurtherTheyAreThenFadeOut() {
        let barrel = ChopBarrel(count: 12)
        let places = barrel.places(front: 11)
        let gaps = (2..<11).map { places[$0 - 1].center.x - places[$0].center.x }.reversed()

        XCTAssertTrue(gaps.allSatisfy { $0 < SpotTokens.chopBarrelSide && $0 > 0 })
        XCTAssertGreaterThan(gaps.first ?? 0, SpotTokens.chopBarrelSide * 0.85)
        XCTAssertTrue(zip(gaps, gaps.dropFirst()).allSatisfy { $0 > $1 }, "\(gaps)")
        XCTAssertEqual(places[11 - Int(SpotTokens.chopBarrelFadeStart)].opacity, 1)
        XCTAssertTrue(places[..<(11 - Int(SpotTokens.chopBarrelFadeEnd) + 1)].allSatisfy { $0.opacity == 0 })
    }

    func testEveryChopStaysInsideTheCardAndClearOfTheFrontChopAndTheLines() {
        let lines = SpotTokens.chopBarrelLanePad + SpotTokens.chopBarrelSide + SpotTokens.chopBarrelLaneGap
        for count in [2, 3, 12] {
            let barrel = ChopBarrel(count: count)
            for step in 0...(count - 1) * 20 {
                let front = Double(step) / 20
                for (index, place) in barrel.places(front: front).enumerated() {
                    XCTAssertGreaterThanOrEqual(place.center.x - place.side / 2, 0)
                    XCTAssertGreaterThanOrEqual(place.center.y - place.side / 2, -0.001)
                    XCTAssertLessThanOrEqual(place.center.y + place.side / 2, barrel.height + 0.001)
                    if abs(front - Double(index)) >= 1 {
                        XCTAssertTrue(place.center.y + place.side / 2 <= lines + 0.001 || place.center.y - place.side / 2 >= barrel.height - lines - 0.001)
                    }
                }
            }
        }
    }

    func testANeighbourNeverTouchesTheFrontChop() {
        let barrel = ChopBarrel(count: 3)
        let places = barrel.places(front: 1)
        for other in [0, 2] {
            let gap = hypot(places[other].center.x - places[1].center.x, places[other].center.y - places[1].center.y)
            XCTAssertGreaterThan(gap, (SpotTokens.chopTile + SpotTokens.chopBarrelSide) / 2)
        }
    }

    func testEachChopMovesLittleForALittleTurn() {
        let barrel = ChopBarrel(count: 12)
        for step in 0..<(11 * 50) {
            let one = barrel.places(front: Double(step) / 50)
            let next = barrel.places(front: Double(step + 1) / 50)
            for (a, b) in zip(one, next) {
                XCTAssertLessThan(hypot(a.center.x - b.center.x, a.center.y - b.center.y), 6, "at \(Double(step) / 50)")
            }
        }
    }

    func testSizeOpacityAndMarkChangeLittleForALittleTurn() {
        let barrel = ChopBarrel(count: 12)
        for step in 0..<(11 * 200) {
            let one = barrel.places(front: Double(step) / 200)
            let next = barrel.places(front: Double(step + 1) / 200)
            for (a, b) in zip(one, next) {
                XCTAssertLessThan(abs(a.side - b.side), 1, "at \(Double(step) / 200)")
                XCTAssertLessThan(abs(a.opacity - b.opacity), 0.02, "at \(Double(step) / 200)")
                XCTAssertLessThan(abs(a.focus - b.focus), 0.02, "at \(Double(step) / 200)")
            }
        }
    }

    func testADragMovesTheFrontChopAlongThePathByTheSameLength() {
        let barrel = ChopBarrel(count: 12)
        for start in [0.0, 1.0] {
            var at = barrel.place(of: Int(start), front: start).center
            for dragged in stride(from: CGFloat(1), through: 120, by: 1) {
                let next = barrel.place(of: Int(start), front: barrel.front(from: start, dragged: dragged)).center
                XCTAssertEqual(hypot(next.x - at.x, next.y - at.y), 1, accuracy: 0.05, "\(start) by \(dragged)")
                at = next
            }
        }
    }

    func testADragDownBringsNewerRunsToTheFrontAndUpOlderOnes() {
        let barrel = ChopBarrel(count: 6)

        XCTAssertGreaterThan(barrel.front(from: 2, dragged: 10), 2)
        XCTAssertLessThan(barrel.front(from: 2, dragged: -10), 2)
        XCTAssertEqual(barrel.front(from: 2, dragged: 0), 2)
    }

    func testAPullPastTheEndsGivesWayAndSettlesBack() {
        let barrel = ChopBarrel(count: 4)
        let past = barrel.front(from: 3, dragged: 60)

        XCTAssertGreaterThan(past, 3)
        XCTAssertLessThan(past - 3, barrel.front(from: 1, dragged: 60) - 1)
        XCTAssertLessThan(barrel.front(from: 0, dragged: -60), 0)
        XCTAssertEqual(barrel.settle(from: 3, flung: 60), 3)
        XCTAssertEqual(barrel.settle(from: 0, flung: -60), 0)
    }

    func testAReleaseSettlesOnTheNearestRunOrWhereAFlickCarriesIt() {
        let barrel = ChopBarrel(count: 12)

        XCTAssertEqual(barrel.settle(from: 5, flung: 4), 5)
        XCTAssertEqual(barrel.settle(from: 5, flung: 60), 6)
        XCTAssertGreaterThan(barrel.settle(from: 5, flung: 400), 7)
        XCTAssertEqual(barrel.settle(from: 5, flung: 4000), 11)
        XCTAssertLessThan(barrel.settle(from: 5, flung: -400), 3)
    }

    func testTheLinesOfTheNearestRunShowAndCrossfadeMidTurn() {
        let barrel = ChopBarrel(count: 3)

        XCTAssertEqual((0..<3).map { barrel.linesOpacity(of: $0, front: 1) }, [0, 1, 0])
        XCTAssertEqual(barrel.linesOpacity(of: 1, front: 1.5), barrel.linesOpacity(of: 2, front: 1.5), accuracy: 0.001)
        XCTAssertEqual(barrel.linesOpacity(of: 2, front: 2.4), 1)
        for step in 0..<400 {
            XCTAssertLessThan(abs(barrel.linesOpacity(of: 1, front: Double(step) / 200) - barrel.linesOpacity(of: 1, front: Double(step + 1) / 200)), 0.02)
        }
    }
}
