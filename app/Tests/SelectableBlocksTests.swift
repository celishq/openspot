import XCTest
@testable import OpenspotCore

final class SelectableBlocksTests: XCTestCase {
    private let grouped = """
    frame=
    class=gap-inner

    box=list
    role=list

    text=fruit
    parent=list
    value=Fruit

    item=apple
    parent=list
    title=Apple

    item=pear
    parent=list
    title=Pear
    selectable=false

    text=nuts
    parent=list
    value=Nuts

    number=walnut
    parent=list
    title=Walnut
    value=3
    selectable=true
    """

    func testAnItemIsSelectableUnlessItSaysSoAndAnyOtherKindOnlyWhenItSays() {
        let frame = Frame(text: grouped)

        XCTAssertEqual(frame.items.map(\.run), ["fruit", "apple", "pear", "nuts", "walnut"])
        XCTAssertEqual(frame.items.map(\.isSelectable), [false, true, false, false, true])
    }

    func testAListLaysOutATextAsARowThatShowsItsWords() {
        let check = FrameCheck(text: grouped)

        XCTAssertEqual(check.partFaults, [])
        XCTAssertEqual(check.output.items.first?.title, "Fruit")
    }

    func testATextInAFrameWithNoLayoutIsARowThatCannotBeSelected() {
        let check = FrameCheck(text: "text=a\nvalue=A\n\nitem=b\ntitle=B\n")

        XCTAssertEqual(check.partFaults, [])
        XCTAssertEqual(check.output.items.map(\.isSelectable), [false, true])
    }

    func testASelectableBlockTakesTheKeysOfAPressWithNoFault() {
        let text = "frame=\nclass=gap-inner\n\ntext=song\nvalue=Night drive\nselectable=true\naction=play\nwait=Starting\nclose=false\ndata.path=/a\n"

        XCTAssertEqual(FrameCheck(text: text).partFaults, [])
        XCTAssertEqual(FrameCheck(text: "frame=\nclass=gap-inner\n\ntext=song\nvalue=Night drive\naction=play\n").partFaults, ["the part song has an unknown key: action"])
    }

    func testAButtonTakesValuesOfItsOwnWithNoFault() {
        XCTAssertEqual(FrameCheck(text: "frame=\nclass=gap-inner\n\nbutton=go\ntitle=Go\ndata.path=/a\n").partFaults, [])
        XCTAssertEqual(FrameCheck(text: "frame=\nclass=gap-inner\n\ntext=a\nvalue=A\ndata.path=/a\n").partFaults, ["the part a has an unknown key: data.path"])
    }

    func testTheArrowsAndTheFirstSelectionSkipTheBlocksThatCannotBeSelected() {
        var list = ItemList(items: Frame(text: grouped).items)

        XCTAssertEqual(list.selectedItem?.run, "apple")
        list.move(by: 1)
        XCTAssertEqual(list.selectedItem?.run, "walnut")
        list.move(by: 1)
        XCTAssertEqual(list.selectedItem?.run, "walnut")
        list.moveLine(by: -1)
        XCTAssertEqual(list.selectedItem?.run, "apple")
        list.moveLine(by: -1)
        XCTAssertEqual(list.selectedItem?.run, "apple")
        list.moveLine(by: 1, toEdge: true)
        XCTAssertEqual(list.selectedItem?.run, "walnut")
        list.select(run: "nuts")
        XCTAssertEqual(list.selectedItem?.run, "walnut")
        list.search("")
        list.selectFirst()
        XCTAssertEqual(list.selectedItem?.run, "apple")
        XCTAssertTrue(list.isOnFirstLine)
    }

    func testTheHotkeysNumberOnlyTheBlocksThatCanBeSelected() {
        var list = ItemList(items: Frame(text: grouped).items)
        list.take(hotkeys: true)

        XCTAssertEqual(list.number(of: "apple"), 1)
        XCTAssertEqual(list.number(of: "walnut"), 2)
        XCTAssertNil(list.number(of: "fruit"))
    }

    func testAListWithNothingToSelectSelectsNothing() {
        let list = ItemList(items: Frame(text: "text=a\nvalue=A\n").items)

        XCTAssertNil(list.selectedItem)
    }

    func testThePointerFindsNoRowThatCannotBeSelected() {
        let list = ItemList(items: Frame(text: "text=a\nvalue=A\n\nitem=b\ntitle=B\n").items)
        let step = SpotTokens.listRow + SpotTokens.listRowGap

        XCTAssertNil(list.scrollingRows.item(at: 1))
        XCTAssertEqual(list.scrollingRows.item(at: step + 1)?.run, "b")
    }

    func testAPeekBelongsToAnySelectableBlock() {
        let frame = Frame(text: "text=a\nvalue=A\nselectable=true\n\nbox=pa\nrole=peek\nparent=a\n\ntext=big\nparent=pa\nvalue=Big\n")

        XCTAssertEqual(frame.errors, [])
        XCTAssertEqual(frame.items.first?.peek.map(\.firstLine), ["box=pa", "text=big"])
        XCTAssertNotNil(frame.items.first.flatMap { Peek(item: $0) })
    }

    func testAPlacedBlockWithSelectableTrueTakesTheFocusAndStandsForItsRow() throws {
        let text = "frame=\nclass=gap-inner\n\ntext=title\nvalue=Report\n\nnumber=cpu\ntitle=CPU\nvalue=40\nselectable=true\ndata.core=all\n\nbutton=reload\ntitle=Reload\n"
        let frame = Frame(text: text)
        let sheet = SheetParts(output: frame)

        XCTAssertEqual(sheet.focusOrder.map(\.id), ["cpu", "reload"])
        XCTAssertEqual(frame.picks["cpu"]?.carried, [.init(key: "openspot.item.data.core", value: "all")])
        XCTAssertNil(frame.picks["title"])
    }

    func testATextRightBeforeAGroupIsTheGroupsHeadingAndNoRow() {
        let text = "box=list\nrole=list\n\ntext=fruit\nparent=list\nvalue=Fruit\n\nbox=fruits\nparent=list\n\nitem=apple\nparent=fruits\n\nbox=nuts\nparent=list\n\nitem=walnut\nparent=nuts\n"
        let frame = Frame(text: text)
        let list = ItemList(items: frame.items)

        XCTAssertEqual(frame.items.map(\.run), ["apple", "walnut"])
        XCTAssertEqual(frame.items.map(\.section), ["Fruit", nil])
        XCTAssertEqual(list.sectionStarts, ["apple": "Fruit"])
        XCTAssertEqual(list.selectedItem?.run, "apple")
    }

    func testAnItemDrawsAChildSwitchOrNumberAsItsControl() {
        let text = "box=list\nrole=list\n\nitem=keep\nparent=list\ntitle=Keep awake\n\nfield=display\nparent=keep\ntype=bool\nvalue=true\n\nitem=pods\nparent=list\ntitle=AirPods\n\nnumber=level\nparent=pods\nvariant=ring\nvalue=40\nmax=100\n"
        let check = FrameCheck(text: text)
        let items = check.output.items

        XCTAssertEqual(check.partFaults, [])
        XCTAssertEqual(check.output.errors, [])
        XCTAssertEqual(items.map(\.run), ["keep", "pods"])
        XCTAssertEqual(items.map(\.isToggle), [true, false])
        XCTAssertEqual(items.first?.isOn, true)
        XCTAssertEqual(items.first?.switchID, "display")
        XCTAssertNil(items.first?.number)
        XCTAssertEqual(items.last?.number?.text, "40")
    }
}
