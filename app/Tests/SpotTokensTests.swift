import XCTest
@testable import OpenspotCore

final class SpotTokensTests: XCTestCase {
    func testTheToastsWindowHoldsTheWholeShadowOfItsGlass() {
        XCTAssertGreaterThanOrEqual(SpotTokens.toastRoom, 2 * CGFloat(SpotTokens.backdrop.shadow))
        XCTAssertGreaterThanOrEqual(SpotTokens.toastRoom, SpotTokens.toastMargin)
    }

    func testATwoLineToastIsAsTallAsTheSystemsToast() {
        XCTAssertEqual(SpotTokens.toastIconSide(hasDetail: true) + 2 * SpotTokens.toastIconInset, 52, accuracy: 1)
    }

    func testTheIconOfAOneLineToastIsSmallerThanOfATwoLineToast() {
        XCTAssertLessThan(SpotTokens.toastIconSide(hasDetail: false), SpotTokens.toastIconSide(hasDetail: true))
    }

    func testTheFieldIsOneRowAndGrowsDownByTheRoomItHolds() {
        let row = SpotTokens.fieldRect(room: 0)
        let held = SpotTokens.fieldRect(room: 40)

        XCTAssertEqual(row.height, SpotTokens.cell)
        XCTAssertEqual(held.origin, row.origin)
        XCTAssertEqual(held.width, row.width)
        XCTAssertEqual(held.height - row.height, 40)
    }

    func testAPictureInARoomOneLineHighIsARowIcon() {
        XCTAssertEqual(SpotTokens.pictureSide(in: CGSize(width: 80, height: 26)), SpotTokens.listIconSize)
        XCTAssertEqual(SpotTokens.pictureSide(in: CGSize(width: 80, height: SpotTokens.listRow)), SpotTokens.listIconSize)
    }

    func testACardScaledToAnIconSideIsThatSide() {
        XCTAssertEqual(SpotTokens.attachmentCard * SpotTokens.cardScale(on: SpotTokens.glyph), SpotTokens.glyph, accuracy: 0.001)
        XCTAssertEqual(SpotTokens.attachmentCard * SpotTokens.cardScale(on: SpotTokens.listIconSize), SpotTokens.listIconSize, accuracy: 0.001)
    }

    func testAPictureFillsMostOfABiggerRoomAndNeverOutgrowsIt() {
        for room in [CGSize(width: 100, height: 120), CGSize(width: 16, height: 30)] {
            let side = SpotTokens.pictureSide(in: room)
            let smaller = min(room.width, room.height)
            XCTAssertLessThanOrEqual(side, smaller, "\(room)")
            XCTAssertGreaterThan(side, smaller / 2, "\(room)")
        }
    }

    func testTheArrowsHeadsShowWhetherTheCardCanGrowOrShrink() {
        let sizes: [SpotSize] = [.small, .wide, .square]
        XCTAssertEqual(SpotSize.small.reach(among: sizes).grows, true)
        XCTAssertEqual(SpotSize.small.reach(among: sizes).shrinks, false)
        XCTAssertEqual(SpotSize.wide.reach(among: sizes).grows, true)
        XCTAssertEqual(SpotSize.wide.reach(among: sizes).shrinks, true)
        XCTAssertEqual(SpotSize.square.reach(among: sizes).grows, false)
        XCTAssertEqual(SpotSize.square.reach(among: sizes).shrinks, true)
    }

    func testAFloatingListHoldsAShortLineForEachSectionTitle() {
        let list = ItemList(items: Frame(text: "box=devices\nrole=list\n\ntext=heading\nparent=devices\nvalue=Nearby\n\nbox=nearby\nparent=devices\n\nitem=mouse\nparent=nearby\ntitle=Mouse\n\nitem=keyboard\nparent=nearby\ntitle=Keyboard\n").items)

        XCTAssertEqual(SpotTokens.sheetRect(list.lines, top: .bare).size, SpotTokens.sheetRect(ListLines(rows: 3, perLine: 1, sections: 1), top: .bare).size)
        XCTAssertEqual(SpotTokens.sheetRect(ListLines(rows: 3, perLine: 1), top: .bare).size.height - SpotTokens.sheetRect(list.lines, top: .bare).size.height, SpotTokens.listRow - SpotTokens.listSection)
    }

    func testAFloatingSheetWithRowsSetApartHoldsTheRuleAsThePanelDoes() {
        let plain = SpotTokens.sheetRect(ListLines(rows: 6, perLine: 1), top: .bare).size
        let apart = SpotTokens.sheetRect(ListLines(rows: 6, perLine: 1, setsApart: true), top: .bare).size
        let panel = SpotTokens.sheetRect(ListLines(rows: 6, setsApart: true)).height - SpotTokens.sheetRect(ListLines(rows: 6)).height

        XCTAssertEqual(apart.height - plain.height, panel)
        XCTAssertGreaterThan(panel, 0)
    }

    func testAFormTallerThanTheSheetScrollsItsFieldsAndKeepsSaveInsideTheSheet() {
        let field = ItemForm.Field(name: "a", label: "A")
        let tall = ItemForm(title: "Tall", fields: (0..<12).map { ItemForm.Field(name: "f\($0)", label: "F") })
        let short = ItemForm(title: "Short", fields: [field])

        let rect = SpotTokens.formRect(tall)
        XCTAssertEqual(rect.height, SpotTokens.sheetMaxHeight)
        let fields = SpotTokens.formFieldsHeight(tall)
        XCTAssertEqual(SpotTokens.sheetFieldDrop + fields + SpotTokens.formFieldGap + SpotTokens.listRow + SpotTokens.padding, rect.height, accuracy: 0.5)
        XCTAssertLessThan(SpotTokens.formFieldsHeight(short), fields)
    }
}
