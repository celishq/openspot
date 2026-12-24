import XCTest
@testable import OpenspotCore

final class SheetLayoutTests: XCTestCase {
    private func output(_ text: String) -> Frame {
        Frame(text: text)
    }

    private func placement(_ text: String) throws -> SheetParts {
        try XCTUnwrap(SheetParts(output: output(text)))
    }

    func testAStillSheetOfPartsAndAListEndsUnderItsLastRow() {
        let sheet = { (rows: Int) in
            StillSheet(output: self.output("frame=\nclass=gap-inner\n\ntext=a\nvalue=A\n\nbox=list\nrole=list\n" + (0..<rows).map { "\nitem=i\($0)\nparent=list\ntitle=I\n" }.joined())).size.height
        }

        XCTAssertLessThan(sheet(4), SpotTokens.sheetMaxHeight)
        XCTAssertEqual(sheet(4) - sheet(3), SpotTokens.listRow + SpotTokens.listRowGap)
    }

    func testOnlyAMultilineFieldWithNoHeightAndNoPlaceTakesTheFreeHeight() {
        let cases: [(field: String, grows: Bool?)] = [
            ("field=a\ntitle=Name\n", nil),
            ("field=a\nvariant=multiline\n", true),
            ("field=a\nvariant=multiline\nclass=h-20\n", nil),
            ("field=a\nvariant=multiline\nclass=absolute inset-0\n", nil)
        ]

        for (field, grows) in cases {
            XCTAssertEqual(output("frame=\nclass=gap-inner\n\n\(field)\nbutton=b\ntitle=Go\n").tree.node("a")?.style.grows, grows, field)
        }
    }

    func testTheCheckTakesTheClassGrowOnABlock() {
        XCTAssertEqual(FrameCheck(text: "frame=\nclass=gap-inner\n\nfield=f\nvariant=multiline\nclass=grow\n").partFaults, [])
    }

    func testRowsFitTheRoomTheyAreGivenNotTheWholeSheet() {
        let three = ListLines(rows: 3).rowsHeight

        XCTAssertTrue(ListLines(rows: 3).fits())
        XCTAssertTrue(ListLines(rows: 3).fits(in: three))
        XCTAssertFalse(ListLines(rows: 3).fits(in: three - 1))
        XCTAssertGreaterThan(SpotTokens.sheetRect(ListLines(rows: 3)).height, three)
    }

    func testASheetWithASearchKeepsRoomForItsFieldOverItsParts() throws {
        let numbers = "number=cpu\nvariant=series\nclass=h-20\nvalue=1\nvalue=2\n\nbox=list\nrole=list\n\ntext=a\nparent=list\nvalue=A\n"
        let still = try XCTUnwrap(SheetParts(output: output("frame=\nclass=gap-inner\n\n" + numbers)))
        let searched = try XCTUnwrap(SheetParts(output: output("frame=\nclass=gap-inner\n\nfield=find\nvariant=search\n\n" + numbers)))

        XCTAssertFalse(still.top.hasField)
        XCTAssertTrue(searched.top.hasField)
        XCTAssertEqual(still.height, SpotTokens.partsMaxHeight)
        XCTAssertEqual(searched.height, SpotTokens.partsMaxHeight - SpotTokens.partFieldRoom)
    }

    func testABlockThatDoesNotGrowKeepsTheHeightOfItsLines() throws {
        let grown = try placement("frame=\nclass=gap-inner\n\nfield=note\nvariant=multiline\n\nbutton=go\ntitle=Go\n")
        let kept = try placement("frame=\nclass=gap-inner\n\nfield=note\n\nbutton=go\ntitle=Go\n")

        XCTAssertEqual(grown.height, SpotTokens.partsMaxHeight)
        XCTAssertEqual(try placement(picker).height, SpotTokens.partsMaxHeight)
        XCTAssertLessThan(kept.height, SpotTokens.partsMaxHeight)
    }

    private let picker = """
    frame=
    class=gap-inner

    field=tone
    type=choice
    title=Tone
    value=x

    option=x
    parent=tone
    title=X

    box=a
    role=list
    class=grid grid-cols-7

    item=1
    parent=a
    title=one
    icon=😀
    """

    func testRowsAndPartsShareOneSheet() throws {
        let linesCheck = FrameCheck(text: picker)
        let lines = linesCheck.output

        XCTAssertEqual(lines.items.map(\.glyph), ["😀"])
        XCTAssertEqual(lines.perLine, 7)
        XCTAssertEqual(linesCheck.sheetFaults, [])
        XCTAssertFalse(try XCTUnwrap(SheetParts(output: lines)).takesArrows)
    }

    func testRowsAloneNeedNoLayout() {
        let linesCheck = FrameCheck(text: "box=a\nrole=list\nclass=grid grid-cols-7\n\nitem=1\nparent=a\ntitle=one\nicon=😀\n")
        let lines = linesCheck.output

        XCTAssertEqual(lines.perLine, 7)
        XCTAssertEqual(linesCheck.sheetFaults, [])
        XCTAssertEqual(output("item=1\ntitle=one\n").perLine, nil)
    }

    func testAHotkeyFieldTakesTwoLinesOfTheFullWidth() throws {
        let sheet = try placement("frame=\nclass=gap-inner\n\nfield=key\ntype=shortcut\n")

        XCTAssertEqual(sheet.height, 2 * SpotTokens.listRow + SpotTokens.partGap)
    }

    func testAPartStartsWithItsPartKey() throws {
        let first = output("frame=\nclass=gap-inner\n\nnumber=job\ntitle=Copying\nvalue=30\nmax=100\n")
        let later = output("frame=\nclass=gap-inner\n\nblock=progress\npart=job\ncell=p\ntitle=Copying\nlevel=30\n")

        XCTAssertEqual(first.parts.first?.number?.fill, 0.3)
        XCTAssertEqual(later.parts, [])
        XCTAssertEqual(later.errors, ["block=progress"])
    }

    func testACheckOfOneSheetReportsWhatCannotBeRead() {
        XCTAssertEqual(FrameCheck(text: "frame=\nclass=gap-inner\n\ntext=a\nvalue=A\n").sheetFaults, [])
        XCTAssertEqual(FrameCheck(text: "frame=\nclass=gap-inner\n\ntitle=A\n\ntext=a\nvalue=A\n").sheetFaults, ["cannot read the block that starts: title=A"])
        XCTAssertEqual(FrameCheck(text: "frame=\nclass=gap-inner\n").sheetFaults, ["the sheet has no parts"])
        XCTAssertEqual(FrameCheck(text: "item=home\ntitle=Home\n\nfield=vpn\ntype=bool\ntitle=VPN\nvalue=true\n\nbutton=forget\ntitle=Forget\n").sheetFaults, [])
        XCTAssertEqual(FrameCheck(text: "number=battery\ntitle=Battery\nvalue=84\nmax=100\nunit=%\n").sheetFaults, [])
    }

    func testTheLevelOfASliderIsAFaultOutsideItsRange() {
        func faults(_ text: String) -> [String] { FrameCheck(text: text).partFaults }

        XCTAssertEqual(faults("frame=\nclass=gap-inner\n\nfield=a\ntype=number\nvariant=slider\nvalue=255\n"), ["the part a has a level of 255, outside 0 to 100"])
        XCTAssertEqual(faults("frame=\nclass=gap-inner\n\nfield=a\ntype=number\nvariant=slider\nvalue=255\nmax=255\n"), [])
    }

    func testAViewNodeGrowsToShareTheFreeHeight() {
        let kinds = BlockKind.kinds(views: ["chart": "/spots/usage.spot/chart.swift"])
        let text = "frame=\nclass=gap-inner\n\nchart=chart\npoint=1\n\nbutton=go\ntitle=Go\n"

        XCTAssertEqual(Frame(text: text, kinds: kinds).tree.node("chart")?.style.grows, true)
        XCTAssertEqual(FrameCheck(text: text, kinds: kinds).sheetFaults, [])
    }
}
