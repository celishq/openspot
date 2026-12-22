import XCTest
@testable import OpenspotCore

final class TreeFaultsTests: XCTestCase {
    func testAShortcutFieldTakesShake() {
        let text = "frame=\nclass=gap-inner\n\nfield=float\ntype=shortcut\ntitle=Float\nshake=true\n"

        XCTAssertEqual(FrameCheck(text: text).partFaults, [])
    }

    func testAKeyThatOpenspotReadsTwiceOnAViewIsReportedAndAKeyOfTheViewMayRepeat() {
        let kinds = BlockKind.kinds(views: ["meter": "/spot/meter.swift"])
        let text = "frame=\n\nmeter=level\nvalue=1\nvalue=2\nday=1\nday=2\ntitle=A\ntitle=B\n"

        XCTAssertEqual(SpotCheck.brokenBlocks(in: text, kinds: kinds), [
            "the block meter=level has title twice, as a value with a new line prints. Print each value from data with openspot_kv, openspot_item or esc"
        ])
    }

    func testATextShorterThanItsWordsIsReported() {
        let text = "frame=\nclass=gap-inner\n\ntext=name\nvalue=Home\nclass=h-4 font-heading\n"

        XCTAssertEqual(FrameCheck(text: text).partFaults, ["the text name is 16pt tall, so its words are cut. Give it more room"])
    }

    func testOnlyOnePartOfATreeCanBeStrong() {
        let text = "frame=\nclass=flex-row gap-inner\n\nbutton=save\ntitle=Save\nclass=bg-accent\n\nbutton=send\ntitle=Send\nclass=bg-accent\n"

        XCTAssertEqual(FrameCheck(text: text).partFaults, ["only one button can use bg-accent"])
    }

    func testATitleThatMayNotFitItsPlaceInARowIsReported() {
        let switches = (1...4).map { "field=s\($0)\ntype=bool\ntitle=A switch with a long title \($0)\nvalue=true\n" }.joined(separator: "\n")
        let text = "frame=\nclass=flex-row gap-inner\n\n" + switches

        XCTAssertEqual(FrameCheck(text: text).partFaults, (1...4).map { "the title of the part s\($0) may not fit its cell" })
        XCTAssertEqual(FrameCheck(text: "frame=\nclass=gap-inner\n\n" + switches).partFaults, [])
    }

    func testASymbolSmallerThanAListIconFitsTheSizeItsClassGives() {
        let text = "frame=\nclass=flex-row gap-inner\n\npicture=icon\nclass=size-4 shrink-0 text-accent\nvalue=magnifyingglass\n\ntext=a\nclass=grow\nvalue=Find\n"

        XCTAssertEqual(FrameCheck(text: text).partFaults, [])
    }

    func testATextThatTruncatesOrClampsAcceptsItsCut() {
        let title = "A text with a very long title that runs on"
        func faults(_ classes: String) -> [String] {
            FrameCheck(text: "frame=\nclass=flex-row gap-inner\n\ntext=a\nvalue=\(title)\nclass=\(classes)\n\ntext=b\nvalue=\(title)\nclass=\(classes)\n").partFaults.filter { $0.contains("may not fit") }
        }

        XCTAssertEqual(faults("truncate"), [])
        XCTAssertEqual(faults("line-clamp-2"), [])
    }

    func testATreeThatScrollsIsNeverTooTall() {
        let texts = (1...20).map { "text=t\($0)\nvalue=Line \($0)\n" }.joined(separator: "\n")
        let text = "frame=\nclass=gap-inner\n\nfield=note\nvariant=multiline\nvalue=Hi\n\n" + texts

        XCTAssertEqual(FrameCheck(text: text).partFaults, [])
    }

    func testAFrameWhoseOnlyClassIsOneVariantOnOneBlockHasNoLayout() {
        let frame = Frame(text: "number=cpu\nclass=menubar:flex\nvalue=12\nmax=100\n\nitem=note\ntitle=Busy\n")

        XCTAssertFalse(frame.tree.isWritten)
        XCTAssertEqual(frame.items.map(\.run), ["cpu", "note"])
        XCTAssertEqual(frame.parts, [])
    }


    func testABoxInAGroupAndABlockInAnItemAreReported() {
        let text = "frame=\n\nbox=list\nrole=list\n\nbox=group\nparent=list\n\nbox=inner\nparent=group\n\nitem=a\nparent=group\ntitle=A\n\ntext=b\nparent=a\nvalue=B\n"

        XCTAssertEqual(FrameCheck(text: text).partFaults, [
            "the box inner sits inside the group group, so it and the blocks inside it do not show. A group is one level deep",
            "the block b sits inside the item a, so it does not show. An item is one block"
        ])
    }

    func testAnItemOutsideAListIsReportedAsText() {
        let text = "frame=\nclass=gap-inner\n\nitem=head\ntitle=Photos\n\nbox=list\nrole=list\n\nitem=sea\nparent=list\ntitle=Sea\n"

        XCTAssertEqual(FrameCheck(text: text).partFaults, ["the item head sits outside a list, so it is no row. Print it as text=head"])
    }

    func testARoleThatNoBoxHasIsReportedAndEachRoleIsTaken() {
        func faults(_ role: String) -> [String] {
            FrameCheck(text: "frame=\nclass=gap-inner\n\ntext=a\nvalue=A\n\nbox=b\nrole=\(role)\nparent=\(role == "peek" ? "a" : "")\n").partFaults.filter { $0.contains("role") }
        }

        XCTAssertEqual(faults("giude"), ["the box b has an unknown role: giude. Use list, peek, stack or guide"])
        XCTAssertEqual(["list", "peek", "stack", "guide"].flatMap(faults), [])
    }
}
