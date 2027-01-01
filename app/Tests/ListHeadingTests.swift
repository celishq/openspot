import CoreGraphics
@testable import OpenspotCore
import XCTest

final class ListHeadingTests: XCTestCase {
    private static let page = """
        frame=

        box=all
        role=list
        recents=false

        item=since
        parent=all
        title=Since May
        selectable=false

        item=orders-heading
        parent=all
        variant=heading
        title=Orders
        icon=bag
        action=route push "~orders/"

        item=lamp
        parent=all
        title=Lamp

        item=desk
        parent=all
        title=Desk

        item=stripe-heading
        parent=all
        variant=heading
        title=Stripe
        selectable=false

        item=pro
        parent=all
        title=Pro
        """

    private func list(search: SearchMode = .local) -> ItemList {
        ItemList(items: Frame(text: Self.page).items, search: search)
    }

    func testAListStartsOnItsFirstRowAndAnArrowReachesTheHeadingOverIt() {
        var list = list()
        XCTAssertEqual(list.selectedItem?.run, "lamp")
        list.moveLine(by: -1)
        XCTAssertEqual(list.selectedItem?.run, "orders-heading")
        XCTAssertNotNil(list.selectedItem?.move)
        list.moveLine(by: 1)
        list.moveLine(by: 1)
        list.moveLine(by: 1)
        XCTAssertEqual(list.selectedItem?.run, "pro")
    }

    func testAHeadingStaysSelectedWhenItsPageComesAgain() {
        var list = list()
        list.moveLine(by: -1)
        list.replace(Frame(text: Self.page.replacingOccurrences(of: "title=Lamp", with: "title=Lamp, refunded")).items)
        XCTAssertEqual(list.selectedItem?.run, "orders-heading")
    }

    func testAHeadingWithNoRowYetGivesItsPlaceToTheFirstRowThatComes() {
        let items = Frame(text: Self.page).items
        var list = ItemList(items: Array(items.prefix(2)))
        list.replace(items)
        XCTAssertEqual(list.selectedItem?.run, "lamp")
    }

    func testAPointFindsTheRowsAroundALowerHeading() {
        let rows = list().scrollingRows
        let step = SpotTokens.listRow + SpotTokens.listRowGap
        XCTAssertNil(rows.item(at: 1))
        XCTAssertEqual(rows.item(at: step + 1)?.run, "orders-heading")
        XCTAssertEqual(rows.item(at: step + SpotTokens.listHeading + SpotTokens.listRowGap + 1)?.run, "lamp")
    }

    func testTheHeightOfAListCountsEachHeadingAsItIsDrawn() {
        let list = list()
        XCTAssertEqual(list.lines.rowsHeight, 4 * SpotTokens.listRow + 2 * SpotTokens.listHeading + 5 * SpotTokens.listRowGap, accuracy: 0.01)
    }

    func testASearchOfTheListFindsRowsAndNoHeading() {
        var list = list()
        list.search("o")
        XCTAssertEqual(Set(list.shown.map(\.run)), ["pro"])
        list.search("")
        XCTAssertEqual(list.shown.count, 6)
    }

    func testASearchOfTheSpotKeepsTheHeadingsOfItsAnswer() {
        var list = list(search: .script)
        list.search("lamp")
        list.answer(Array(Frame(text: Self.page).items[1...2]), to: "lamp")
        XCTAssertEqual(list.shown.map(\.run), ["orders-heading", "lamp"])
        XCTAssertEqual(list.selectedItem?.run, "lamp")
    }

    func testASelectionOfManyAndTheNumbersOfRowsLeaveAHeadingOut() {
        var list = list()
        list.take(hotkeys: true)
        XCTAssertEqual(list.item(numbered: 1)?.run, "lamp")
        var picked = RowSelection()
        picked.add(list.shown)
        XCTAssertEqual(picked.items.map(\.run), ["lamp", "desk", "pro"])
    }

    func testAnItemTakesNoOtherVariant() {
        XCTAssertEqual(FrameCheck(text: Self.page).partFaults, [])
        XCTAssertEqual(FrameCheck(text: "item=a\nvariant=loud\n").partFaults, ["the item a has an unknown variant: loud. Use heading"])
    }
}
