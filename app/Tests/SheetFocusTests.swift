import XCTest
@testable import OpenspotCore

final class SheetFocusTests: XCTestCase {
    private func panel(_ text: String) throws -> SheetParts {
        try XCTUnwrap(SheetParts(output: Frame(text: text)))
    }

    private let confetti = """
    frame=
    class=gap-inner

    field=look
    type=choice
    title=Look
    value=gold

    option=colorful
    parent=look
    title=Colorful

    option=gold
    parent=look
    title=Gold

    field=key
    type=shortcut
    title=Shortcut
    value=option+c

    box=foot
    class=flex-row gap-inner

    button=make
    parent=foot
    title=Make with AI

    button=play
    parent=foot
    class=bg-accent
    title=Play
    close=true
    """

    func testTheArrowsReachEachPartInTheOrderItIsDrawn() throws {
        var sheet = try panel(confetti)

        XCTAssertEqual(sheet.focusOrder.map(\.id), ["look", "key", "make", "play"])
        XCTAssertEqual(sheet.selectedPart?.id, "look")
        sheet.moveLine(by: 1)
        XCTAssertEqual(sheet.selectedPart?.id, "key")
        sheet.moveLine(by: 1)
        XCTAssertEqual(sheet.selectedPart?.id, "make")
        sheet.move(by: 1)
        XCTAssertEqual(sheet.selectedPart?.id, "play")
        sheet.move(by: 1)
        sheet.moveLine(by: 1)
        XCTAssertEqual(sheet.selectedPart?.id, "play")
        sheet.moveLine(by: -2)
        XCTAssertEqual(sheet.selectedPart?.id, "look")
        sheet.moveLine(by: -1)
        XCTAssertEqual(sheet.selectedPart?.id, "look")
    }

    func testAMoveToAnotherLineTakesThePartClosestAcross() throws {
        var sheet = try panel("frame=\nclass=gap-inner\n\nbox=top\nclass=flex-row gap-inner\n\nbutton=a\nparent=top\ntitle=A\n\nbutton=b\nparent=top\ntitle=B\n\nbox=bottom\nclass=flex-row gap-inner\n\nbutton=c\nparent=bottom\ntitle=C\n\nbutton=d\nparent=bottom\ntitle=D\n")

        sheet.move(by: 1)
        sheet.moveLine(by: 1)
        XCTAssertEqual(sheet.selectedPart?.id, "d")
        sheet.move(by: -1)
        sheet.moveLine(by: -1)
        XCTAssertEqual(sheet.selectedPart?.id, "a")
    }

    func testTheSideArrowsMoveAlongALineOfAGrid() throws {
        let button = { (id: String, style: String) in "button=\(id)\nparent=keys\ntitle=\(id)\nclass=\(style)\n\n" }
        var sheet = try panel("frame=\nclass=gap-inner\n\nbox=keys\nclass=grid grid-cols-2 gap-inner\n\n" + button("a", "") + button("unseen", "hidden") + button("b", "") + button("wide", "col-span-2") + button("c", ""))

        sheet.move(by: 1)
        XCTAssertEqual(sheet.selectedPart?.id, "b")
        sheet.move(by: 1)
        XCTAssertEqual(sheet.selectedPart?.id, "b")
        sheet.moveLine(by: 1)
        XCTAssertEqual(sheet.selectedPart?.id, "wide")
        sheet.moveLine(by: 1)
        XCTAssertEqual(sheet.selectedPart?.id, "c")
    }

    func testAFieldTakesTheFocusFirstAndTheArrowsLeaveIt() throws {
        var sheet = try panel("frame=\nclass=gap-inner\n\nbutton=reload\ntitle=Reload\n\nfield=note\nvalue=Hello\n\nfield=level\ntype=number\nvariant=slider\nvalue=50\n")

        XCTAssertTrue(sheet.takesArrows)
        XCTAssertEqual(sheet.selectedPart?.id, "note")
        sheet.moveLine(by: -1)
        XCTAssertEqual(sheet.selectedPart?.id, "reload")
        sheet.moveLine(by: 2)
        XCTAssertEqual(sheet.selectedPart?.id, "level")
    }

    func testAPartWithNothingToUseTakesNoFocus() throws {
        let sheet = try panel("frame=\nclass=gap-inner\n\ntext=mac\nvalue=This Mac\n\nfield=log\nvalue=Done\nreadonly=true\n\nfield=wifi\ntype=bool\nvalue=true\n")

        XCTAssertEqual(sheet.focusOrder.map(\.id), ["wifi"])
    }

    func testAClickIntoAFieldGivesItTheFocus() throws {
        var sheet = try panel("frame=\nclass=flex-row gap-inner\n\nbutton=reload\ntitle=Reload\n\nfield=note\nvalue=Hello\n")

        sheet.focus("reload")
        XCTAssertEqual(sheet.selectedPart?.id, "reload")
        sheet.focus("nothing")
        XCTAssertEqual(sheet.selectedPart?.id, "reload")
    }

    func testTheRowsKeepTheArrowsUntilTheFocusLeavesThemForThePartsBelow() throws {
        var sheet = try panel("frame=\nclass=gap-inner\n\nbutton=top\ntitle=Top\n\nbox=list\nrole=list\n\nbutton=add\ntitle=Add\n\ntext=a\nparent=list\nvalue=A\n")

        XCTAssertFalse(sheet.takesArrows)
        XCTAssertNil(sheet.selectedPart)
        XCTAssertEqual(sheet.focusOrder.map(\.id), ["top", "add"])
        XCTAssertTrue(sheet.leaveRows())
        XCTAssertEqual(sheet.selectedPart?.id, "add")
        sheet.moveLine(by: -1)
        XCTAssertNil(sheet.selectedPart)
    }

    func testRowsWithNoPartBelowKeepTheFocus() throws {
        var sheet = try panel("frame=\nclass=gap-inner\n\nbutton=top\ntitle=Top\n\nbox=list\nrole=list\n\ntext=a\nparent=list\nvalue=A\n")

        XCTAssertFalse(sheet.leaveRows())
        XCTAssertNil(sheet.selectedPart)
    }

    private let placed = "frame=\nclass=gap-inner\n\nbox=one\nclass=peek:flex-row\n\nbutton=a\nparent=one\ntitle=A\n\nbutton=b\nparent=one\ntitle=B\n\nbox=two\nclass=light:flex-row\n\nbutton=c\nparent=two\ntitle=C\n\nbutton=d\nparent=two\ntitle=D\n"

    func testTheFocusLinesFollowThePlaceAndTheAppearanceTheSheetShowsIn() throws {
        var sheet = try XCTUnwrap(SheetParts(output: Frame(text: placed), variants: [.sheet, .dark]))
        XCTAssertEqual(sheet.focusOrder.map(\.id), ["a", "b", "c", "d"])
        sheet.moveLine(by: 1)
        XCTAssertEqual(sheet.selectedPart?.id, "b")

        var float = try XCTUnwrap(SheetParts(output: Frame(text: placed), variants: [.peek, .light]))
        float.moveLine(by: 1)
        XCTAssertEqual(float.selectedPart?.id, "c")
        float.move(by: 1)
        XCTAssertEqual(float.selectedPart?.id, "d")
    }

    func testANodeThatShowsOnlyInAPeekIsAPartOfThePeekAlone() throws {
        let text = "frame=\nclass=gap-inner\n\nbutton=a\ntitle=A\n\nbutton=b\ntitle=B\nclass=hidden peek:flex\n\nbutton=c\ntitle=C\nclass=hidden card:flex\n"
        let sheet = try XCTUnwrap(SheetParts(output: Frame(text: text), variants: [.sheet, .dark]))
        var float = sheet
        float.show(in: [.peek, .dark])

        XCTAssertEqual(sheet.parts.map(\.id), ["a"])
        XCTAssertEqual(sheet.focusOrder.map(\.id), ["a"])
        XCTAssertEqual(sheet.height, SpotTokens.listRow)
        XCTAssertEqual(float.parts.map(\.id), ["a", "b"])
        XCTAssertEqual(float.focusOrder.map(\.id), ["a", "b"])
        XCTAssertEqual(float.height, 2 * SpotTokens.listRow + SpotTokens.partGap)
    }


    func testThePartsAboveTheItemsTakeTheFocusInTheOrderOfTheTree() throws {
        var sheet = try panel("frame=\nclass=gap-inner\n\nfield=wifi\ntype=bool\ntitle=Wi-Fi\nvalue=true\n\nbox=list\nrole=list\n\ntext=a\nparent=list\nvalue=A\n\nfield=note\ntitle=Note\n")

        XCTAssertEqual(sheet.focusOrder.map(\.id), ["wifi", "note"])
        XCTAssertNil(sheet.selectedPart)
        XCTAssertTrue(sheet.leaveRows())
        XCTAssertEqual(sheet.selectedPart?.id, "note")
        XCTAssertTrue(sheet.moveLine(by: -1))
        XCTAssertNil(sheet.selectedPart)
        XCTAssertTrue(sheet.leaveRows(upward: true))
        XCTAssertEqual(sheet.selectedPart?.id, "wifi")
        XCTAssertTrue(sheet.moveLine(by: 1))
        XCTAssertNil(sheet.selectedPart)
    }


    func testASearchFieldInALayoutTakesItsPlaceInTheTreeAndTheSheetHasNoFieldRow() throws {
        let text = "frame=\nclass=gap-inner\n\ntext=intro\nvalue=Saved\n\nfield=find\nvariant=search\nclass=bg-tile\n\nbox=list\nrole=list\n\ntext=a\nparent=list\nvalue=A\n"
        let sheet = try panel(text)

        XCTAssertTrue(sheet.placesSearch)
        XCTAssertEqual(sheet.top, SheetTop(header: 0, hasField: false))
        XCTAssertEqual(sheet.tree.children, ["intro", "find", "list"])
        XCTAssertEqual(sheet.tree.node("find")?.isSearch, true)
        XCTAssertEqual(Frame(text: text).search, .local)
    }
}
