import XCTest
@testable import OpenspotCore

final class BoxPlacementsTests: XCTestCase {
    func testABoxIsPlacedOnceForEachProposal() {
        var placements = BoxPlacements()
        var placed = 0
        let place = { placed += 1; return BoxLayout.Placement(size: CGSize(width: 10, height: 20), frames: []) }

        _ = placements.placement(width: nil, height: nil, place)
        _ = placements.placement(width: 100, height: nil, place)
        _ = placements.placement(width: nil, height: nil, place)
        let last = placements.placement(width: 100, height: nil, place)

        XCTAssertEqual(placed, 2)
        XCTAssertEqual(last.size, CGSize(width: 10, height: 20))
    }
}
