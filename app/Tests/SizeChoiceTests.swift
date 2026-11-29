import XCTest
@testable import OpenspotCore

final class SizeChoiceTests: XCTestCase {
    func testACornerPulledDownARowFromTheOriginTakesTheSquare() {
        let choice = SizeChoice(id: "a", start: .wide, choices: [.small, .wide, .square])

        let pointer = choice.corner(movedBy: CGSize(width: 0, height: SpotTokens.cell + SpotTokens.rowGap))

        XCTAssertEqual(choice.choices, [.wide, .small, .square])
        XCTAssertEqual(choice.nearest(to: pointer), .square)
        XCTAssertEqual(choice.rect(of: .square), CGRect(x: 0, y: 0, width: SpotTokens.width(columns: 2), height: SpotTokens.height(rows: 2)))
    }

    func testAChoiceWithNoOtherSizeKeepsItsStart() {
        let choice = SizeChoice(id: "a", start: .wide, choices: [])

        XCTAssertEqual(choice.choices, [.wide])
        XCTAssertEqual(choice.nearest(to: CGPoint(x: 1000, y: 1000)), .wide)
    }
}
