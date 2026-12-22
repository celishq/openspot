import XCTest
@testable import OpenspotCore

final class GuideBoxTests: XCTestCase {
    private let guide = """
    frame=

    box=guide
    role=guide
    title=Draw an icon
    detail=Square by square

    item=pick
    parent=guide
    title=Pick a card
    icon=command

    item=save
    parent=guide
    title=Save it
    icon=checkmark

    button=start
    parent=guide
    title=Start
    class=bg-accent
    """

    func testAGuideHoldsItsHeadingItsRowsAndItsButtonsInThatOrder() {
        let tree = Frame(text: guide).tree

        XCTAssertTrue(tree.isWritten)
        XCTAssertEqual(tree.children, ["guide"])
        XCTAssertEqual(tree.node("guide")?.children, ["guide.head", "guide.rows", "guide.buttons"])
        XCTAssertEqual(tree.node("guide.title")?.title, "Draw an icon")
        XCTAssertEqual(tree.node("guide.detail")?.title, "Square by square")
        XCTAssertEqual(tree.node("guide.rows")?.children, ["pick", "save"])
        XCTAssertEqual(tree.node("pick")?.children, ["pick.icon", "pick.title"])
        XCTAssertEqual(tree.node("guide.buttons")?.children, ["start"])
    }

    func testTheRowsOfAGuideAreNoItemsToSelectOrSearch() {
        let frame = Frame(text: guide)

        XCTAssertEqual(frame.items, [])
        XCTAssertTrue(frame.picks.isEmpty)
        XCTAssertEqual(frame.search, .off)
        XCTAssertFalse(frame.showsRows)
    }

    func testRowsLieFurtherApartWhenOneHasADetail() {
        let plain = Frame(text: guide).tree
        let detailed = Frame(text: guide.replacingOccurrences(of: "title=Save it", with: "title=Save it\ndetail=Or press Return")).tree

        XCTAssertEqual(plain.node("guide.rows")?.style, Style(classes: "gap-3 px-1.5 pt-4"))
        XCTAssertEqual(detailed.node("guide.rows")?.style, Style(classes: "gap-4 px-1.5 pt-4"))
        XCTAssertEqual(detailed.node("save.words")?.children, ["save.title", "save.detail"])
    }

    func testAGuideWithNoRowsOrButtonsDrawsNoEmptyBoxForThem() {
        let tree = Frame(text: "frame=\n\nbox=guide\nrole=guide\ntitle=All set\n").tree

        XCTAssertEqual(tree.node("guide")?.children, ["guide.head"])
        XCTAssertEqual(tree.node("guide.head")?.children, ["guide.title"])
    }

    func testAFieldLiesBetweenTheHeadingAndTheButtonsOfAGuide() {
        let text = "frame=\n\nbox=guide\nrole=guide\ntitle=Press its keys\n\nbox=body\nparent=guide\nclass=pt-3\n\nfield=key\nparent=body\ntype=shortcut\n\nbutton=save\nparent=guide\ntitle=Save\n"
        let tree = Frame(text: text).tree

        XCTAssertEqual(tree.node("guide")?.children, ["guide.head", "body", "guide.buttons"])
        XCTAssertEqual(tree.node("body")?.children, ["key"])
        XCTAssertEqual(FrameCheck(text: text).sheetFaults, [])
    }

    func testTheButtonsOfAGuideComeLastWhereverTheyArePrinted() {
        let text = "frame=\n\nbox=guide\nrole=guide\ntitle=Hi\n\nbutton=go\nparent=guide\ntitle=Go\n\ntext=note\nparent=guide\nvalue=Note\n\nitem=row\nparent=guide\ntitle=Row\n"

        XCTAssertEqual(Frame(text: text).tree.node("guide")?.children, ["guide.head", "guide.rows", "note", "guide.buttons"])
    }

    func testAGuideHiddenOnTheCardTakesNoRoomOnThePanel() {
        let hidden = guide.replacingOccurrences(of: "role=guide", with: "role=guide\nclass=card:hidden")

        XCTAssertFalse(Frame(text: guide).shape.isEmpty)
        XCTAssertTrue(Frame(text: hidden).shape.isEmpty)
    }

    func testALaterFrameChangesARowOfTheGuide() {
        let drawn = FrameStream(guide, after: nil).drawn
        let tree = Frame(text: FrameStream("item=pick\ntitle=Picked", after: drawn).text).tree

        XCTAssertEqual(tree.node("pick.title")?.title, "Picked")
        XCTAssertEqual(tree.node("guide.rows")?.children, ["pick", "save"])
    }

    func testTheCheckTakesAGuideAndStillReportsATitleOnAnotherBox() {
        let plain = "frame=\nclass=gap-inner\n\nbox=plain\ntitle=Hi\n\ntext=a\nparent=plain\nvalue=A\n"

        XCTAssertEqual(FrameCheck(text: guide).sheetFaults, [])
        XCTAssertEqual(FrameCheck(text: plain).partFaults, ["the part plain has an unknown key: title"])
    }
}
