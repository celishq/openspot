import XCTest
@testable import OpenspotCore

final class ViewTreePartsTests: XCTestCase {
    private let kinds = BlockKind.all + [BlockKind(view: "liquid", source: "/spots/liquid.swift")]

    func testAViewNodeWithNoSizeClassTakesTheFreeHeight() {
        let tree = Frame(text: "frame=\nclass=gap-2\n\nliquid=fill\nvalue=84\n\nliquid=low\nclass=h-24\n", kinds: kinds).tree

        XCTAssertEqual(tree.node("fill")?.style.grows, true)
        XCTAssertNil(tree.node("low")?.style.grows)
    }

    func testARepeatedKeyOnAViewNodeIsNoFault() {
        let text = "liquid=fill\nlevel=1\nlevel=2\n\ntext=b\nvalue=B\nclass=grow\nclass=truncate\n"

        XCTAssertEqual(SpotCheck.brokenBlocks(in: text, kinds: kinds).count, 1)
        XCTAssertTrue(SpotCheck.brokenBlocks(in: text, kinds: kinds)[0].hasPrefix("the block text=b has class twice"))
    }

    func testTheRowsThatAViewNodeGetsCarryTheirBlocks() throws {
        let text = "frame=\nclass=gap-2\n\nliquid=fill\n\nbox=list\nrole=list\n\nitem=a\nparent=list\ntitle=A\n"
        let output = Frame(text: text, kinds: kinds)

        XCTAssertNotNil(output.tree.node("fill")?.source)
        XCTAssertEqual(output.rows, [["item", "a", "parent", "list", "title", "A"]])
    }

    func testTheCheckOfATreeChecksEachNodeAsAPart() {
        let text = "frame=\nclass=gap-2\n\ntext=a\nvalue=A\ncolor=blue\n\nbutton=go\ntitle=Go\nlook=round\n\nfield=show\ntype=bool\nvalue=true\n"
        let faults = FrameCheck(text: text).partFaults

        XCTAssertTrue(faults.contains("the part a needs a color as #rrggbb or accent, good, warn or bad: blue"), "\(faults)")
        XCTAssertTrue(faults.contains("the part go has an unknown key: look"), "\(faults)")
        XCTAssertTrue(faults.contains("a part cannot be called show"), "\(faults)")
        XCTAssertFalse(faults.contains("an item cannot be called show"), "\(faults)")
    }

    func testAButtonWithAScopeIsAnActionWhereverItSits() {
        let frame = Frame(text: "frame=\nclass=gap-2\n\nbutton=copy\ntitle=Copy\nscope=item\n\nbutton=go\ntitle=Go\n")

        XCTAssertEqual(frame.actions.map(\.id), ["copy"])
        XCTAssertEqual(frame.parts.map(\.id), ["go"])
        XCTAssertNil(frame.tree.node("copy"))
    }

    func testATreeSearchesItsItemsOnlyWithASearchField() {
        let bare = Frame(text: "frame=\nclass=gap-2\n\nbox=list\nrole=list\n\ntext=a\nparent=list\nvalue=A\n")
        let searched = Frame(text: "frame=\nclass=gap-2\n\nfield=find\nvariant=search\n\nbox=list\nrole=list\n\ntext=a\nparent=list\nvalue=A\n")

        XCTAssertEqual(bare.search, .off)
        XCTAssertEqual(searched.search, .local)
        XCTAssertEqual(Frame(text: "text=a\nvalue=A\n").search, .local)
    }

    func testASearchFieldOverRowsInSectionsAloneShowsTheSearchFieldRow() throws {
        let output = Frame(text: "field=find\nvariant=search\n\nbox=list\nrole=list\n\ntext=heading\nparent=list\nvalue=B\n\nbox=b\nparent=list\n\nitem=a\nparent=b\ntitle=A\n")
        let sheet = try XCTUnwrap(SheetParts(output: output))

        XCTAssertEqual(output.search, .local)
        XCTAssertFalse(sheet.placesSearch)
        XCTAssertTrue(sheet.top.hasField)
        XCTAssertEqual(output.items.map(\.section), ["B"])
    }

    func testASearchFieldsPlaceholderGivesTheWordsAfterSearch() {
        XCTAssertEqual(Frame(text: "field=find\nvariant=search\nplaceholder=Search or type minutes\n\nitem=a\ntitle=A\n").searchPrompt, "or type minutes")
        XCTAssertEqual(Frame(text: "field=find\nvariant=search\nplaceholder=processes\n\nitem=a\ntitle=A\n").searchPrompt, "processes")
        XCTAssertNil(Frame(text: "field=find\nvariant=search\n\nitem=a\ntitle=A\n").searchPrompt)
    }

    func testASearchFieldBesideOnlyAListShowsTheSheetsOwnSearchRow() throws {
        let output = Frame(text: "frame=\n\nfield=search\nvariant=search\n\nbox=items\nrole=list\n\nitem=a\nparent=items\ntitle=A\n\nbutton=edit\nparent=items\ntitle=Edit\n")
        let sheet = try XCTUnwrap(SheetParts(output: output))

        XCTAssertEqual(output.search, .local)
        XCTAssertFalse(sheet.placesSearch)
        XCTAssertTrue(sheet.top.hasField)
    }

    func testASearchFieldWithNoItemsShowsTheSearchInItsPlace() throws {
        let output = Frame(text: "frame=\nclass=gap-inner\n\nfield=find\nvariant=search\n\ntext=a\nvalue=A\n")
        let sheet = try XCTUnwrap(SheetParts(output: output))

        XCTAssertTrue(sheet.placesSearch)
        XCTAssertFalse(sheet.top.hasField)
        XCTAssertTrue(sheet.showsRows)
        XCTAssertEqual(sheet.top.partsRoom, SpotTokens.partsMaxHeight)
    }

    func testATreeSheetIsAsTallAsItsTree() throws {
        let short = try XCTUnwrap(SheetParts(output: Frame(text: "frame=\nclass=gap-inner\n\nfield=a\ntype=bool\ntitle=A\n\nfield=b\ntype=bool\ntitle=B\n")))
        let listed = try XCTUnwrap(SheetParts(output: Frame(text: "frame=\nclass=gap-inner\n\nfield=a\ntype=bool\ntitle=A\n\nbox=list\nrole=list\n\ntext=b\nparent=list\nvalue=B\n")))

        XCTAssertEqual(short.height, 2 * SpotTokens.listRow + SpotTokens.partGap)
        XCTAssertEqual(listed.height, listed.top.partsRoom)
    }

    func testAViewPinnedOverItsBoxFillsTheSheet() throws {
        let panel = try XCTUnwrap(SheetParts(output: Frame(text: "frame=\nclass=relative\n\nliquid=level\nclass=absolute inset-0\nvalue=0.7\n", kinds: kinds)))

        XCTAssertEqual(panel.height, panel.top.partsRoom)
    }

    func testAMultilineFieldTakesTheFreeHeightAndGrowWorksOnANode() {
        let tree = Frame(text: "frame=\nclass=gap-2\n\nfield=note\nvariant=multiline\n\nfield=short\nvariant=multiline\nclass=h-20\n\nfield=name\n\ntext=a\nvalue=A\nclass=grow\n").tree

        XCTAssertEqual(tree.node("note")?.style.grows, true)
        XCTAssertNil(tree.node("short")?.style.grows)
        XCTAssertNil(tree.node("name")?.style.grows)
        XCTAssertEqual(tree.node("a")?.style.grows, true)
    }

    func testAFieldWithNoTypeIsOneLineAndAMultilineFieldHoldsSeveral() throws {
        let parts = Frame(text: "frame=\nclass=gap-2\n\nfield=name\nvalue=Ann\n\nfield=note\nvariant=multiline\nvalue=a\\nb\n").parts

        XCTAssertEqual(parts.map(\.isMultiline), [false, true])
        XCTAssertEqual(parts.map(\.fillsHeight), [false, true])
    }

    func testANodeHiddenInTheSheetIsNoPartOfTheSheet() {
        let frame = Frame(text: "frame=\nclass=gap-2\n\nfield=a\ntype=bool\ntitle=A\nclass=hidden card:flex\n\nfield=b\ntype=bool\ntitle=B\n")

        XCTAssertEqual(frame.parts.map(\.id), ["b"])
        XCTAssertEqual(frame.face.parts.map(\.id), ["a", "b"])
    }

    func testANodeHiddenInTheSheetTakesNoGap() throws {
        let hidden = try XCTUnwrap(SheetParts(output: Frame(text: "frame=\nclass=gap-8\n\nfield=a\ntype=bool\ntitle=A\n\ntext=b\nvalue=B\nclass=hidden wide:flex\n\nfield=c\ntype=bool\ntitle=C\nclass=sheet:hidden\n\nfield=d\ntype=bool\ntitle=D\n")))
        let shown = try XCTUnwrap(SheetParts(output: Frame(text: "frame=\nclass=gap-8\n\nfield=a\ntype=bool\ntitle=A\n\nfield=d\ntype=bool\ntitle=D\n")))

        XCTAssertEqual(hidden.height, shown.height)
    }

    func testAChoiceIsAListOnlyByItsTypeAndAMenuWithoutOne() {
        let options = { (id: String) in "option=\(id)-x\nparent=\(id)\nvalue=x\ntitle=X\n\noption=\(id)-y\nparent=\(id)\nvalue=y\ntitle=Y\n" }
        let frame = Frame(text: "frame=\nclass=gap-2\n\nfield=tall\ntype=choice\nclass=h-24\n\n\(options("tall"))\nfield=grown\ntype=choice\nclass=grow\n\n\(options("grown"))\nfield=list\ntype=choice\nvariant=list\n\n\(options("list"))")
        let control = { (id: String) in frame.parts.first { $0.id == id }?.control }

        XCTAssertEqual(control("tall"), .menu([.init(id: "x", title: "X"), .init(id: "y", title: "Y")], value: nil))
        XCTAssertEqual(control("grown"), .menu([.init(id: "x", title: "X"), .init(id: "y", title: "Y")], value: nil))
        XCTAssertEqual(control("list"), .list([.init(id: "x", title: "X"), .init(id: "y", title: "Y")], value: nil))
    }
}
