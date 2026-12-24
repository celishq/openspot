import XCTest
@testable import OpenspotCore

final class ActionMenuFrameTests: XCTestCase {
    private let bounds = CGRect(x: 16, y: 166, width: 437, height: 500)
    private let height: CGFloat = 200

    private func card(column: Int, row: Int = 0, columns: Int = 1) -> CGRect {
        SpotPlacement(index: 0, row: row, column: column, size: SpotSize(columns: columns, rows: 1)).rect
            .offsetBy(dx: SpotTokens.halo, dy: SpotTokens.panelTop)
    }

    private func place(_ item: CGRect) -> CGRect {
        ActionMenuFrame(item: item, height: height, bounds: bounds).rect
    }

    func testTheMenuOfACardOnTheLeftOpensToItsRightAtItsTop() {
        let item = card(column: 1)

        let menu = ActionMenuFrame(item: item, height: height, bounds: bounds)

        XCTAssertEqual(menu.rect.minX, item.maxX + SpotTokens.placeGap)
        XCTAssertEqual(menu.rect.minY, item.minY)
        XCTAssertEqual(menu.side, .left)
        XCTAssertEqual(menu.stillEdge, .top)
    }

    func testAMenuAtThePointerThatFitsNeitherUnderNorOverItsRowOpensBesideTheRow() {
        let row = CGRect(x: 20, y: 380, width: 200, height: 30)
        let pointer = CGPoint(x: 90, y: 395)

        let menu = ActionMenuFrame(row: row, pointer: pointer, height: 400, bounds: CGRect(x: 0, y: 0, width: 1000, height: 700))

        XCTAssertEqual(menu.rect.minX, row.maxX + SpotTokens.placeGap)
        XCTAssertEqual(menu.rect.maxY, 700)
        XCTAssertFalse(menu.rect.intersects(row))
    }

    func testAMenuAtThePointerNearTheRightEdgeOpensToThePointersLeft() {
        let row = CGRect(x: 600, y: 100, width: 390, height: 30)
        let pointer = CGPoint(x: 900, y: 115)

        let menu = ActionMenuFrame(row: row, pointer: pointer, height: 200, bounds: CGRect(x: 0, y: 0, width: 1000, height: 700))

        XCTAssertEqual(menu.rect.maxX, pointer.x)
        XCTAssertEqual(menu.rect.minY, row.maxY + SpotTokens.placeGap)
        XCTAssertEqual(menu.side, .right)
    }

    func testTheMenuOfACardOnTheRightOpensToItsLeft() {
        let item = card(column: 2)

        let menu = ActionMenuFrame(item: item, height: height, bounds: bounds)

        XCTAssertEqual(menu.rect.maxX, item.minX - SpotTokens.placeGap)
        XCTAssertEqual(menu.side, .right)
        XCTAssertEqual(menu.stillEdge, .top)
    }

    func testTheMenuOfAWideCardOpensUnderItOnItsSide() {
        let left = card(column: 0, columns: 2)
        let right = card(column: 2, columns: 2)

        XCTAssertEqual(place(left).minY, left.maxY + SpotTokens.placeGap)
        XCTAssertEqual(place(left).minX, left.minX)
        XCTAssertEqual(place(right).maxX, right.maxX)
        XCTAssertEqual(ActionMenuFrame(item: right, height: height, bounds: bounds).side, .right)
        XCTAssertEqual(ActionMenuFrame(item: right, height: height, bounds: bounds).stillEdge, .top)
    }

    func testTheMenuOfARowNearTheBottomOpensOverIt() {
        let row = CGRect(x: 103, y: 600, width: 263, height: 40)

        let menu = ActionMenuFrame(item: row, height: height, bounds: bounds)

        XCTAssertEqual(menu.rect.maxY, row.minY - SpotTokens.placeGap)
        XCTAssertEqual(menu.rect.minX, row.minX)
        XCTAssertEqual(menu.side, .left)
        XCTAssertEqual(menu.stillEdge, .bottom)
    }

    func testTheMenuStaysInItsBounds() {
        let low = card(column: 0, row: 6)
        let tall = ActionMenuFrame(item: CGRect(x: 103, y: 300, width: 263, height: 40), height: 480, bounds: bounds).rect

        XCTAssertEqual(place(low).maxY, bounds.maxY)
        XCTAssertTrue(bounds.contains(tall))
        XCTAssertTrue(bounds.contains(place(card(column: 3))))
    }

    func testASearchShortensTheMenuFromTheEdgeAwayFromItsItem() {
        let low = ActionMenuFrame(item: CGRect(x: 103, y: 600, width: 263, height: 40), height: height, bounds: bounds)
        let high = ActionMenuFrame(item: card(column: 0), height: height, bounds: bounds)

        XCTAssertEqual(low.stillEdge, .bottom)
        XCTAssertEqual(high.stillEdge, .top)
        XCTAssertEqual(low.rect(height: 80).maxY, low.rect.maxY)
        XCTAssertEqual(high.rect(height: 80).minY, high.rect.minY)
        XCTAssertEqual(high.rect(height: 80).height, 80)
    }

    func testTheMenuOfACentredItemKeepsToItsLeftEdgeAtAnyScale() {
        for item in [card(column: 0, columns: 4), card(column: 1, columns: 2)] {
            for shift in [-0.000001, 0.000001] {
                let scaled = item.insetBy(dx: -item.width * 0.02, dy: -1).offsetBy(dx: shift, dy: 0)

                XCTAssertEqual(place(scaled).minX, scaled.minX)
                XCTAssertEqual(ActionMenuFrame(item: scaled, height: height, bounds: bounds).side, .left)
            }
            XCTAssertEqual(place(item).minX, item.minX)
        }
    }

    func testTheStillEdgeIsTheEdgeNearerTheItem() {
        let middle = card(column: 0, row: 3)
        let pushedUp = ActionMenuFrame(item: middle, height: 400, bounds: bounds)

        XCTAssertLessThan(pushedUp.rect.minY, middle.minY)
        XCTAssertEqual(pushedUp.stillEdge, .top)
        XCTAssertEqual(ActionMenuFrame(item: card(column: 0, row: 6), height: height, bounds: bounds).stillEdge, .bottom)
    }

    func testTheMenuOfAFullWidthItemOverShortContentLiesUnderIt() {
        let item = card(column: 0, columns: 4)

        let menu = ActionMenuFrame(item: item, height: 116, bounds: ActionMenuFrame.bounds(under: SpotTokens.panelTop)).rect

        XCTAssertEqual(menu.minY, item.maxY + SpotTokens.placeGap)
        XCTAssertLessThanOrEqual(menu.maxY, SpotTokens.sevenRowHeight - SpotTokens.halo - SpotTokens.hintBlock)
    }

    func testTheRowUnderAPointSkipsTheFieldOnTheStillEdge() throws {
        let actions = ["One", "Two", "Three"].enumerated().map { CommandAction(id: "a\($0.offset)", title: $0.element) }
        let spot = Spot(id: "a", name: "A", url: URL(fileURLWithPath: "/bin/true"), kind: .list, openTitle: "Open", frameActions: actions)
        let menu = try XCTUnwrap(ActionMenu(spot: spot, item: SpotItem(title: "One", run: "1")))
        let top = ActionMenuFrame(item: card(column: 0), menu: menu, bounds: bounds)
        let bottom = ActionMenuFrame(item: card(column: 0, row: 6), menu: menu, bounds: bounds)

        XCTAssertEqual(top.fieldRect(of: menu)?.minY, top.rect.minY + SpotTokens.menuPadding)
        XCTAssertEqual(top.row(at: CGPoint(x: top.rect.midX, y: top.rowRect(2, of: menu).midY), of: menu), 2)
        XCTAssertEqual(bottom.fieldRect(of: menu)?.maxY, bottom.rect.maxY - SpotTokens.menuPadding)
        XCTAssertEqual(bottom.row(at: CGPoint(x: bottom.rect.midX, y: bottom.rect.minY + SpotTokens.menuPadding + 1), of: menu), 0)
        XCTAssertNil(top.row(at: CGPoint(x: top.rect.midX, y: top.fieldRect(of: menu)!.midY), of: menu))
    }

    func testTheMissLineOfAMenuOverItsItemLiesAboveTheField() throws {
        let actions = ["One", "Two", "Three"].enumerated().map { CommandAction(id: "a\($0.offset)", title: $0.element) }
        let spot = Spot(id: "a", name: "A", url: URL(fileURLWithPath: "/bin/true"), kind: .list, openTitle: "Open", frameActions: actions)
        var menu = try XCTUnwrap(ActionMenu(spot: spot, item: SpotItem(title: "One", run: "1")))
        let bottom = ActionMenuFrame(item: card(column: 0, row: 6), menu: menu, bounds: bounds)
        menu.search("setsdf")

        XCTAssertNotNil(menu.miss)
        XCTAssertEqual(bottom.stillEdge, .bottom)
        XCTAssertEqual(try XCTUnwrap(bottom.fieldRect(of: menu)).minY, try XCTUnwrap(bottom.lines(of: menu).first).rect.maxY + SpotTokens.menuRowGap)
    }

    func testASubmenuOpensRightOfItsRowWithItsFirstItemLevelWithTheRow() {
        let menu = ActionMenuFrame(item: CGRect(x: 40, y: 200, width: 0, height: 30), height: height, bounds: bounds)
        let row = CGRect(x: menu.rect.minX + SpotTokens.menuPadding, y: menu.rect.minY + 60, width: menu.rect.width - 2 * SpotTokens.menuPadding, height: SpotTokens.menuRow)
        let wide = CGRect(x: 0, y: 0, width: 1000, height: 800)

        let submenu = menu.submenuRect(beside: row, rows: 2, in: wide)

        XCTAssertEqual(submenu.minX, menu.rect.maxX + SpotTokens.submenuGap)
        XCTAssertEqual(submenu.minY + SpotTokens.menuPadding, row.minY)
        XCTAssertEqual(submenu.height, SpotTokens.menuHeight(rows: 2))
    }

    func testASubmenuWithNoRoomOnTheRightOpensLeftOfTheMenuAndStaysInItsBounds() {
        let menu = ActionMenuFrame(item: CGRect(x: 900, y: 600, width: 0, height: 30), height: height, bounds: CGRect(x: 0, y: 0, width: 1000, height: 820))
        let row = CGRect(x: menu.rect.minX + SpotTokens.menuPadding, y: menu.rect.maxY - SpotTokens.menuRow, width: 100, height: SpotTokens.menuRow)
        let window = CGRect(x: 0, y: 0, width: menu.rect.maxX + 20, height: menu.rect.maxY + 10)

        let submenu = menu.submenuRect(beside: row, rows: 4, in: window)

        XCTAssertEqual(submenu.maxX, menu.rect.minX - SpotTokens.submenuGap)
        XCTAssertEqual(submenu.maxY, window.maxY)
        XCTAssertTrue(window.contains(submenu))
    }

    func testAMenuOfAHeadAloneEndsAtItsWordsWithNoDivider() throws {
        let head = try XCTUnwrap(ThingHead(AttachmentChip(source: "tab", app: nil, icon: .symbol("link"), state: .empty("Nothing to attach"))))
        let spot = Spot(id: "a", name: "A", url: URL(fileURLWithPath: "/bin/true"), kind: .list)
        let menu = try XCTUnwrap(ActionMenu(spot: spot, item: nil, showsOpen: false, showsOwn: false, head: head))

        let frame = ActionMenuFrame(item: card(column: 1), menu: menu, bounds: bounds)

        XCTAssertTrue(menu.isHeadAlone)
        XCTAssertEqual(frame.rect.height, head.room - SpotTokens.dividerHeight)
        XCTAssertEqual(frame.rect(of: menu), frame.headRect(of: menu))
    }
}
