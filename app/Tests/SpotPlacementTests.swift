import XCTest
@testable import OpenspotCore

final class SpotPlacementTests: XCTestCase {
    func testASpotMovesAwayFromTheOpenSpotAlongTheSideItLiesOn() {
        let open = SpotPlacement(index: 4, row: 2, column: 1, size: .wide)
        let tall = SpotPlacement(index: 1, row: 0, column: 0, size: .square)
        let cases: [(name: String, spot: SpotPlacement, from: SpotPlacement, away: [Int])] = [
            ("above", SpotPlacement(index: 0, row: 0, column: 0, size: .square), open, [0, -1]),
            ("below", SpotPlacement(index: 0, row: 3, column: 0, size: .strip), open, [0, 1]),
            ("left in the same row", SpotPlacement(index: 0, row: 2, column: 0, size: .small), open, [-1, 0]),
            ("right in the same row", SpotPlacement(index: 0, row: 2, column: 3, size: .small), open, [1, 0]),
            ("beside a tall open spot", SpotPlacement(index: 2, row: 1, column: 2, size: .small), tall, [1, 0]),
            ("the open spot itself", open, open, [0, 0])
        ]

        for (name, spot, from, away) in cases {
            let direction = spot.direction(awayFrom: from)
            XCTAssertEqual([direction.columns, direction.rows], away, name)
        }
    }
}
