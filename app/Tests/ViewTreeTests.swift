import XCTest
@testable import OpenspotCore

final class ViewTreeTests: XCTestCase {
    func testAListRowIsARowAndNoNodeOfTheTree() {
        let plain = Frame(text: "item=a\ntitle=A\n\nitem=b\ntitle=B\n")
        XCTAssertEqual(plain.items.map(\.run), ["a", "b"])
        XCTAssertNil(plain.tree.node("a"))

        let written = Frame(text: "frame=\n\nbox=list\nrole=list\n\ntext=heading\nparent=list\nvalue=Recent\n\nbox=recent\nparent=list\n\nitem=a\nparent=recent\ntitle=A\n\nitem=b\nparent=list\ntitle=B\n")
        XCTAssertEqual(written.tree.listed, ["heading", "recent", "a", "b"])
        XCTAssertNil(written.tree.node("a"))
        XCTAssertNil(written.tree.node("b"))
        XCTAssertNotNil(written.tree.node("recent"))
    }

    private let wifi = """
    frame=
    class=gap-3 p-3

    box=head
    class=flex-row items-center gap-2

    picture=wifi
    parent=head
    value=wifi
    class=text-accent

    text=name
    parent=head
    value=Home
    color=good
    class=grow

    button=forget
    parent=head
    title=Forget
    class=rounded-full

    text=note
    value=Saved
    """

    private func patched(_ patch: String, after base: String) -> ViewTree {
        let drawn = FrameStream(base, after: nil).drawn
        return Frame(text: FrameStream(patch, after: drawn).text).tree
    }

    func testEachBlockSitsInTheNodeItsParentNamesInTheOrderOfItsLines() {
        let tree = Frame(text: wifi).tree

        XCTAssertTrue(tree.isWritten)
        XCTAssertEqual(tree.style, Style(classes: "gap-3 p-3"))
        XCTAssertEqual(tree.children, ["head", "note"])
        XCTAssertEqual(tree.node("head")?.kind, .box)
        XCTAssertEqual(tree.node("head")?.style.arrangement, .row)
        XCTAssertEqual(tree.node("head")?.children, ["wifi", "name", "forget"])
        XCTAssertEqual(tree.node("name")?.parent, "head")
        XCTAssertEqual(tree.node("name")?.style.grows, true)
        XCTAssertEqual(tree.node("name")?.block.value("value"), "Home")
        XCTAssertNil(tree.node("note")?.parent)
        XCTAssertTrue(tree.faults.isEmpty)
    }

    private let battery = """
    frame=
    class=relative

    liquid=level
    class=absolute inset-0
    value=0.72
    color=good

    text=words
    value=72%
    """

    func testAViewOfTheSpotIsAKindOfNodeThatHoldsItsKeysAndItsSource() throws {
        let kinds = BlockKind.all + [BlockKind(view: "liquid", source: "/spots/liquid.swift")]
        let tree = Frame(text: battery, kinds: kinds).tree
        let level = try XCTUnwrap(tree.node("level"))

        XCTAssertEqual(tree.children, ["level", "words"])
        XCTAssertEqual(level.kind.name, "liquid")
        XCTAssertEqual(level.source, "/spots/liquid.swift")
        XCTAssertEqual(level.values["value"], ["0.72"])
        XCTAssertEqual(level.values["color"], ["good"])
        XCTAssertTrue(level.style.isAbsolute)
        XCTAssertNil(tree.node("words")?.source)
    }

    func testAKindThatNoManifestNamesIsSkippedAndReported() {
        let check = FrameCheck(text: battery)

        XCTAssertNil(check.output.tree.node("level"))
        XCTAssertEqual(check.output.tree.children, ["words"])
        XCTAssertTrue(check.sheetFaults.contains("cannot read the block that starts: liquid=level"))
    }

    func testAPatchByIdReplacesTheNodeAndKeepsItsChildren() {
        let tree = patched("box=head\nclass=flex-col\n", after: wifi)

        XCTAssertEqual(tree.node("head")?.style.arrangement, .column)
        XCTAssertEqual(tree.node("head")?.children, ["wifi", "name", "forget"])
        XCTAssertEqual(tree.children, ["head", "note"])
    }

    func testALaterBlockWithTheIdAndKindOfANodePatchesItsKeysAndKeepsItsPlace() throws {
        for tree in [patched("text=name\nvalue=Office\n", after: wifi), Frame(text: wifi + "\n\ntext=name\nvalue=Office\n").tree] {
            let name = try XCTUnwrap(tree.node("name"))
            XCTAssertEqual(name.title, "Office")
            XCTAssertEqual(name.tone, .good)
            XCTAssertEqual(name.style.grows, true)
            XCTAssertEqual(name.parent, "head")
            XCTAssertEqual(tree.node("head")?.children, ["wifi", "name", "forget"])
            XCTAssertTrue(tree.faults.isEmpty)
        }
    }

    func testALaterBlockWithTheIdOfANodeAndAnotherKindReplacesItInItsPlace() throws {
        for tree in [patched("field=name\ntype=bool\ntitle=Wi-Fi\n", after: wifi), Frame(text: wifi + "\n\nfield=name\ntype=bool\ntitle=Wi-Fi\n").tree] {
            let name = try XCTUnwrap(tree.node("name"))
            XCTAssertEqual(name.kind, .toggle)
            XCTAssertEqual(name.title, "Wi-Fi")
            XCTAssertNil(name.tone)
            XCTAssertNil(name.style.grows)
            XCTAssertEqual(tree.node("head")?.children, ["wifi", "name", "forget"])
            XCTAssertTrue(tree.faults.isEmpty)
        }
    }

    func testANewIdJoinsTheEndOfItsParent() {
        let tree = patched("text=speed\nparent=head\nvalue=Fast\n", after: wifi)

        XCTAssertEqual(tree.node("head")?.children, ["wifi", "name", "forget", "speed"])
    }

    func testANewParentMovesTheNode() {
        let out = patched("button=forget\nparent=\n", after: wifi)
        XCTAssertEqual(out.node("head")?.children, ["wifi", "name"])
        XCTAssertEqual(out.children, ["head", "forget", "note"])

        let into = patched("text=note\nparent=head\nvalue=Saved\n", after: wifi)
        XCTAssertEqual(into.node("head")?.children, ["wifi", "name", "forget", "note"])
        XCTAssertEqual(into.children, ["head"])
    }

    func testAFrameWithARootReplacesTheWholeTree() {
        let tree = patched("frame=\n\ntext=only\nvalue=Only\n", after: wifi)

        XCTAssertEqual(tree.children, ["only"])
        XCTAssertNil(tree.node("head"))
    }

    func testAParentThatNamesNoNodeJoinsTheRootAndIsReported() {
        let text = wifi + "\n\ntext=lost\nparent=gone\nvalue=Lost\n"

        XCTAssertEqual(Frame(text: text).tree.children, ["head", "note", "lost"])
        XCTAssertTrue(FrameCheck(text: text).partFaults.contains("the part lost names the parent gone, which no part has"))
    }

    func testANodeInsideItselfJoinsTheRootAndIsReported() {
        let text = "frame=\nclass=gap-2\n\nbox=a\nparent=b\n\nbox=b\nparent=a\n"
        let tree = Frame(text: text).tree

        XCTAssertEqual(tree.children, ["a"])
        XCTAssertEqual(tree.node("a")?.children, ["b"])
        XCTAssertEqual(tree.faults, ["the part a sits inside itself"])
    }

    func testAnUnknownClassIsReported() {
        let text = "frame=\nclass=p-3 glow\n\ntext=name\nvalue=Home\nclass=grow card:blink\n"

        XCTAssertEqual(FrameCheck(text: text).partFaults, [
            "the root has an unknown class: glow",
            "the part name has an unknown class: card:blink"
        ])
    }

    func testTheDataPlaceOfAnItemIsNoParentAndNoFault() {
        let text = "item=shrink\ntitle=Shrink\ndata.place=Files\n"
        let check = FrameCheck(text: text)

        XCTAssertFalse(check.output.tree.isWritten)
        XCTAssertEqual(check.output.tree.children, ["shrink"])
        XCTAssertTrue(check.partFaults.isEmpty)
        XCTAssertEqual(check.output.items.map(\.carried), [[TextBlock.Field(key: "openspot.item.data.place", value: "Files")]])
    }

    func testABoxIsNeitherAnItemNorAnError() {
        let frame = Frame(text: "frame=\nclass=gap-inner\n\nbox=head\nclass=flex-row\n\ntext=name\nparent=head\nvalue=Home\n")

        XCTAssertTrue(frame.errors.isEmpty)
        XCTAssertEqual(frame.parts.map(\.id), ["name"])
        XCTAssertTrue(FrameCheck(text: "frame=\nclass=gap-inner\n\nbox=head\n\ntext=name\nparent=head\nvalue=Home\n").partFaults.isEmpty)
    }

    func testOnlyAnItemsBlockOrAClassOnTheRootMakesALayout() {
        let loose = FrameCheck(text: "frame=\n\nbox=head\nclass=flex-row\n\nitem=name\nparent=head\ntitle=Home\nclass=grow\n\nnumber=n\nclass=card:flex\nvalue=1\n")

        XCTAssertFalse(loose.output.tree.isWritten)
        XCTAssertEqual(loose.output.items.map(\.run), ["name", "n"])
        XCTAssertEqual(loose.partFaults, [
            "the part head needs a layout, so give the root a class", "the part name needs a layout, so give the root a class"
        ])
        XCTAssertTrue(Frame(text: "frame=\nclass=gap-inner\n\ntext=a\n").tree.isWritten)
        XCTAssertTrue(Frame(text: "box=list\nrole=list\n\nitem=a\nparent=list\n").tree.isWritten)
    }

    func testAWrittenTreeDrawsEachNodeInTheSheetAndNoneAsAnItem() throws {
        let panel = try XCTUnwrap(SheetParts(output: Frame(text: wifi)))

        XCTAssertTrue(panel.tree.isWritten)
        XCTAssertEqual(panel.tree.children, ["head", "note"])
        XCTAssertEqual(Set(panel.parts.map(\.id)), ["wifi", "name", "forget", "note"])
        XCTAssertTrue(Frame(text: wifi).items.isEmpty)
        XCTAssertLessThan(panel.height, panel.top.partsRoom)
    }

    func testAFrameWithNoTreeWritesItsChoiceOverItsItemsAsATree() throws {
        let output = Frame(text: "field=a\ntype=choice\nvalue=x\n\noption=x\nparent=a\ntitle=X\n\nitem=b\ntitle=B\n")
        let panel = try XCTUnwrap(SheetParts(output: output))

        XCTAssertFalse(output.tree.isWritten)
        XCTAssertEqual(output.search, .local)
        XCTAssertFalse(panel.tree.isWritten)
        XCTAssertEqual(panel.tree.children, ["a", "items"])
        XCTAssertEqual(panel.tree.node("items")?.kind, .items)
        XCTAssertEqual(panel.tree.style.rowGap, Frame(text: "frame=\nclass=gap-inner\n").tree.style.rowGap)
        XCTAssertEqual(output.items.map(\.title), ["B"])
        XCTAssertTrue(panel.showsRows)
        XCTAssertEqual(panel.height, panel.top.partsRoom)
    }

    func testAFrameWithNoTreeAndNoItemsWritesItsChoicesAsATreeOfTheirOwnHeight() throws {
        let panel = try XCTUnwrap(SheetParts(output: Frame(text: "frame=\ntitle=Look\n\nfield=look\ntype=choice\nvalue=x\n\noption=x\nparent=look\ntitle=X\n\nfield=size\ntype=choice\nvalue=s\n\noption=s\nparent=size\ntitle=S\n")))

        XCTAssertFalse(panel.tree.isWritten)
        XCTAssertEqual(panel.tree.children, ["look", "size"])
        XCTAssertFalse(panel.showsRows)
        XCTAssertEqual(panel.height, 2 * SpotTokens.listRow + SpotTokens.partGap)
        XCTAssertEqual(panel.focusOrder.map(\.id), ["look", "size"])
    }

    func testANodeKeepsItsWordsAndItsIcon() {
        let text = "frame=\nclass=gap-2\n\npicture=wifi\nvalue=wifi\n\npicture=cup\nvalue=cups.png\n\ntext=name\nvalue=Home\ncolor=good\n"
        let tree = Frame(text: text).tree

        XCTAssertEqual(tree.node("wifi")?.kind, .picture)
        XCTAssertEqual(tree.node("wifi")?.icon, .symbol("wifi"))
        XCTAssertEqual(tree.node("cup")?.icon, .image("cups.png"))
        XCTAssertEqual(tree.node("name")?.title, "Home")
        XCTAssertNil(tree.node("name")?.detail)
        XCTAssertEqual(tree.node("name")?.value, "Home")
        XCTAssertEqual(tree.node("name")?.tone, .good)
        XCTAssertTrue(FrameCheck(text: text).partFaults.isEmpty)
    }

    func testAListOfChoicesIsAsTallAsItsRowsUpToALimitUnlessItSetsAHeight() {
        func height(_ options: Int, _ class: String = "") -> CGFloat? {
            let field = "frame=\n\nfield=answer\ntype=choice\nvariant=list\n" + `class` + (0..<options).map { "\noption=o\($0)\nparent=answer\ntitle=O\n" }.joined()
            return Frame(text: field).tree.height(in: SpotTokens.partsWidth)
        }
        let rows = { (count: CGFloat) in count * SpotTokens.listRow + (count - 1) * SpotTokens.listRowGap }

        XCTAssertEqual(height(1), rows(1))
        XCTAssertEqual(height(3), rows(3))
        XCTAssertEqual(height(50), rows(CGFloat(SpotTokens.choiceListRows)))
        XCTAssertEqual(height(3, "class=h-32\n"), 128)
    }

    func testEachLeafHasOneNaturalSize() {
        let tree = Frame(text: "frame=\nclass=gap-inner\n\npicture=wifi\nvalue=wifi\n\npicture=cup\nvalue=cups.png\n\nnumber=cpu\nvalue=1\n\nfield=keys\ntype=shortcut\nvalue=cmd+k\n\nbox=list\nrole=list\n").tree
        let icon = SpotTokens.listIconSize
        let cell = SpotTokens.cell

        XCTAssertEqual(tree.node("wifi")?.naturalSize, CGSize(width: icon, height: icon))
        XCTAssertEqual(tree.node("cup")?.naturalSize, CGSize(width: cell, height: cell))
        XCTAssertEqual(tree.node("cpu")?.naturalSize, CGSize(width: cell, height: SpotTokens.listRow))
        XCTAssertEqual(tree.node("keys")?.naturalSize, CGSize(width: cell, height: 2 * SpotTokens.listRow + SpotTokens.partGap))
        XCTAssertEqual(tree.node("list")?.naturalSize, CGSize(width: cell, height: SpotTokens.listRow))
    }

    func testTheClassesOfTheItemsLayOutEachItem() {
        let text = "frame=\nclass=gap-inner\n\nbox=list\nrole=list\nclass=grid grid-cols-4 gap-inner\n\ntext=a\nparent=list\nvalue=A\nclass=bg-tile\n"

        XCTAssertEqual(Frame(text: text).columns, 4)
        XCTAssertEqual(Frame(text: "frame=\n\nbox=list\nrole=list\nclass=gap-inner\n").columns, 1)
    }

    func testATextBeforeABoxInTheItemsTitlesTheItemsInsideItAndTheSectionFontIsOnlyALook() {
        let text = "frame=\n\nbox=list\nrole=list\n\ntext=heading\nparent=list\nvalue=Recent\n\nbox=recent\nparent=list\n\nitem=a\nparent=recent\ntitle=A\n\nitem=b\nparent=list\ntitle=B\nclass=font-section\n"
        let frame = Frame(text: text)

        XCTAssertEqual(frame.items.map(\.run), ["a", "b"])
        XCTAssertEqual(frame.items.map(\.section), ["Recent", nil])
        XCTAssertEqual(frame.parts, [])
        XCTAssertEqual(FrameCheck(text: text).partFaults, [])
    }

    func testATextsPaddingIsPartOfItsHeight() throws {
        let plain = try XCTUnwrap(Frame(text: "frame=\n\ntext=a\nvalue=A\n").tree.height(in: SpotTokens.partsWidth))
        let padded = try XCTUnwrap(Frame(text: "frame=\n\ntext=a\nvalue=A\nclass=p-3\n").tree.height(in: SpotTokens.partsWidth))

        XCTAssertEqual(padded, plain + 2 * 3 * SpotTokens.spaceUnit)
    }

    func testABoldHeadingCountsTheLinesItsWiderLettersDraw() throws {
        TextWidth.take { SpotTextWidth.width(of: $0, in: $1) }
        defer { TextWidth.take(nil) }

        for (value, lines) in [("Agenda needs your OK", 2), ("Agenda would like to access your calendars and reminders", 3)] {
            let height = try XCTUnwrap(Frame(text: "frame=\n\nbox=head\nclass=px-1.5\n\ntext=a\nparent=head\nclass=font-heading\nvalue=\(value)\n").tree.height(in: SpotTokens.partsWidth))
            XCTAssertEqual(height, CGFloat(lines) * (CGFloat(SpotTokens.headingFace) + SpotTokens.headingLeading), value)
        }
    }

    func testASubheadingCountsTheLinesItsLettersDraw() throws {
        TextWidth.take { SpotTextWidth.width(of: $0, in: $1) }
        defer { TextWidth.take(nil) }

        let value = "It's not you, it's us. The app stays, and it forgets all of this."
        let height = try XCTUnwrap(Frame(text: "frame=\n\nbox=head\nclass=px-1.5\n\ntext=a\nparent=head\nclass=font-subheading\nvalue=\(value)\n").tree.height(in: SpotTokens.partsWidth))
        XCTAssertEqual(height, 2 * (CGFloat(SpotTokens.leadFace) + SpotTokens.leadLeading))
    }

    func testABodyTextBesideASymbolCountsTheLinesItsLettersDraw() throws {
        TextWidth.take { SpotTextWidth.width(of: $0, in: $1) }
        defer { TextWidth.take(nil) }

        let text = "frame=\n\nbox=row\nclass=flex-row items-center gap-3 px-1.5\n\npicture=icon\nparent=row\nclass=size-4 shrink-0\nvalue=gearshape\n\ntext=a\nparent=row\nclass=grow\nvalue=Name it, and it shows on your panel\n"
        let height = try XCTUnwrap(Frame(text: text).tree.height(in: SpotTokens.partsWidth))
        XCTAssertEqual(height, CGFloat(SpotTokens.layout.type.body) + SpotTokens.textLeading)
    }

    func testATextCountsEachLineItsWordsWrapTo() throws {
        let short = "frame=\n\ntext=a\nvalue=One line\n"
        let long = "frame=\n\ntext=a\nvalue=\(Array(repeating: "words", count: 60).joined(separator: " "))\n"
        let one = try XCTUnwrap(Frame(text: short).tree.height(in: SpotTokens.partsWidth))
        let many = try XCTUnwrap(Frame(text: long).tree.height(in: SpotTokens.partsWidth))
        let cut = try XCTUnwrap(Frame(text: long + "class=truncate\n").tree.height(in: SpotTokens.partsWidth))

        XCTAssertGreaterThanOrEqual(many, 5 * one)
        XCTAssertEqual(many.truncatingRemainder(dividingBy: one), 0)
        XCTAssertEqual(cut, one)
    }

    func testAButtonPlacedInAWrittenTreeIsNoActionSoItNeedsNoTitle() {
        let check = FrameCheck(text: "frame=\nclass=gap-inner\n\nbox=row\nclass=flex-row\n\nbutton=swap\nparent=row\nicon=arrow.up.arrow.down\n")

        XCTAssertEqual(check.partFaults, [])
        XCTAssertEqual(check.output.actions, [])
    }


    func testALaterFrameChangesABlockOfItsOwnKindAndAnOptionStaysWithItsChoice() {
        let base = "frame=\nclass=gap-inner\n\npicture=wifi\nvalue=wifi\n\nfield=net\ntype=choice\nvalue=wifi\n\noption=wifi\nparent=net\ntitle=Wi-Fi\n\ntext=note\nvalue=Note\n"
        let patch = "field=net\ntype=choice\nvalue=lan\n\noption=lan\nparent=net\ntitle=Ethernet\n\noption=wifi\nparent=net\ntitle=Wireless\n"

        let output = Frame(text: FrameStream(patch, after: FrameStream(base, after: nil).drawn).text)

        XCTAssertEqual(output.tree.children, ["wifi", "net", "note"])
        XCTAssertEqual(output.tree.node("wifi")?.kind, .picture)
        XCTAssertEqual(output.parts.first { $0.id == "net" }?.control, .menu([.init(id: "lan", title: "Ethernet"), .init(id: "wifi", title: "Wireless")], value: "lan"))
        XCTAssertEqual(output.errors, [])
        let renamed = Frame(text: FrameStream("option=wifi\nparent=net\ntitle=Air\n", after: FrameStream(base, after: nil).drawn).text)
        XCTAssertEqual(renamed.parts.first { $0.id == "net" }?.control, .menu([.init(id: "wifi", title: "Air")], value: "wifi"))
        XCTAssertEqual(renamed.errors, [])
    }

    func testAButtonGivesItsHoverToTheBlocksInsideIt() throws {
        let tree = Frame(text: "frame=\n\nbutton=go\n\ntext=label\nparent=go\nvalue=Go\nclass=hover:text-accent\n").tree
        let button = try XCTUnwrap(tree.node("go"))

        XCTAssertTrue(tree.tracksHover(button))
        XCTAssertEqual(tree.states(in: [.sheet], pressed: false, hovered: true, selected: false), [.sheet, .hover])
    }
}
