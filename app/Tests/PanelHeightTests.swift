import XCTest
@testable import OpenspotCore

final class PanelHeightTests: XCTestCase {
    private let seven = SpotTokens.height(rows: 7)
    private let nine = SpotTokens.height(rows: 9)

    func testSevenRowsFillThePlainWindowAndDoNotScroll() {
        let height = PanelHeight(cards: seven)

        XCTAssertEqual(height.content, SpotTokens.sevenRowHeight)
        XCTAssertEqual(height.window, SpotTokens.sevenRowHeight)
        XCTAssertFalse(height.scrolls)
    }

    func testMoreRowsGrowIntoTheRoomBelowAndScrollOnceItIsFull() {
        let grown = PanelHeight(cards: nine, in: .panel(roomBelow: 1000))
        let full = PanelHeight(cards: nine, in: .panel(roomBelow: 20))

        XCTAssertEqual(grown.content, SpotTokens.sevenRowHeight + nine - seven)
        XCTAssertFalse(grown.scrolls)
        XCTAssertEqual(full.content, SpotTokens.sevenRowHeight + 20)
        XCTAssertTrue(full.scrolls)
    }

    func testAListOfASearchStaysAtSevenRowsAndKeepsTheRoomBelowUnderItsEnd() {
        let height = PanelHeight(cards: nine, in: .search(roomBelow: 300))

        XCTAssertEqual(height.content, SpotTokens.sevenRowHeight)
        XCTAssertEqual(height.scrollFoot, 300)
        XCTAssertTrue(height.scrolls)
    }

    func testTheCopyInTheHubShowsEachRowAndDoesNotScroll() {
        let height = PanelHeight(cards: nine, in: .hub)

        XCTAssertEqual(height.content, SpotTokens.sevenRowHeight + nine - seven)
        XCTAssertEqual(height.window, height.content)
        XCTAssertFalse(height.scrolls)
    }

    func testTheRoomOfTheFieldAddsToTheHeight() {
        XCTAssertEqual(PanelHeight(cards: 100, fieldRoom: 40).content, PanelHeight(cards: 100).content + 40)
    }
}
