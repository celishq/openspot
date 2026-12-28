import XCTest
@testable import OpenspotCore

final class MarkdownBlockTests: XCTestCase {
    private let folder = URL(fileURLWithPath: "/spots/clock.spot")

    private func shown(_ text: String) -> [String] {
        shown(Readme(text, in: folder).blocks)
    }

    private func shown(_ blocks: [MarkdownBlock]) -> [String] {
        blocks.map { block in
            switch block {
            case .text(let paragraphs): "text " + paragraphs.map { "\($0.level.map { "h\($0) " } ?? "")\(String($0.text.characters))" }.joined(separator: " | ")
            case .list(let items): "list " + items.map { "\($0.depth)\($0.isDone.map { $0 ? "☑" : "☐" } ?? $0.marker) \(String($0.text.characters))" }.joined(separator: " | ")
            case .quote(let text): "> \(String(text.characters))"
            case .code(let text): "code \(text)"
            case .table(let rows): "table " + rows.map { $0.map { String($0.characters) }.joined(separator: ",") }.joined(separator: " | ")
            case .media(let path, let caption): "media \(path) \(caption)"
            case .rule: "rule"
            }
        }
    }

    func testHeadingsAndParagraphsBetweenOtherBlocksAreOneText() {
        XCTAssertEqual(shown("# Clock\n\nTells the time\nof each city.\n\n## Use\n\nPress it.\n\n---\n\nMore."), [
            "text h1 Clock | Tells the time of each city. | h2 Use | Press it.", "rule", "text More."
        ])
    }

    func testAListKeepsTheDepthAndTheMarkerOfEachItem() {
        XCTAssertEqual(shown("- one\n  more\n  - nested\n- two\n\n3. first\n4. second"), [
            "list 0• one more | 1• nested | 0• two", "list 03. first | 04. second"
        ])
    }

    func testATaskOfAListHasABoxInPlaceOfItsMark() {
        XCTAssertEqual(shown("- [ ] Call **Anna**\n- [x] Pay\n  - [X] Rent\n- [a] no box"), ["list 0☐ Call Anna | 0☑ Pay | 1☑ Rent | 0• [a] no box"])
    }

    func testTypedWordsKeepEachLineAndShowAPictureByItsName() {
        XCTAssertEqual(shown(MarkdownBlock.blocks(typed: "Call Anna\nPay rent\n\n- one\n  more\n\n![](https://a.com/x.png)\n![Cat](c.png)")), [
            "text Call Anna | Pay rent".replacingOccurrences(of: " | ", with: "\n"), "list 0• one\nmore", "text x.png\nCat"
        ])
    }

    func testALongTypedTextEndsAtItsLastWholeLineWithinTheLimit() {
        let blocks = MarkdownBlock.blocks(typed: String(repeating: "- a line\n", count: MarkdownBlock.limit))

        guard case .list(let items)? = blocks.first else { return XCTFail("no list") }
        XCTAssertEqual(items.count, MarkdownBlock.limit / 9)
        XCTAssertEqual(items.last.map { String($0.text.characters) }, "a line")
    }

    func testATextWithTheMarkdownVariantIsReadAndGrowsWithItsWords() throws {
        let frame = { (value: String) in Frame(text: "frame=\nclass=gap-inner\n\ntext=a\nvariant=markdown\nvalue=\(value)\n") }
        let short = frame("# Today")
        let long = frame("# Today\\n\\n- [ ] Call Anna\\n- [x] Pay rent")

        XCTAssertEqual(short.tree.node("a")?.markdown.map(shown), ["text h1 Today"])
        XCTAssertEqual(FrameCheck(text: "frame=\nclass=gap-inner\n\ntext=a\nvariant=markdown\nvalue=A\n").partFaults, [])
        XCTAssertGreaterThan(try XCTUnwrap(long.tree.height(in: 300)), try XCTUnwrap(short.tree.height(in: 300)))
        XCTAssertNil(Frame(text: "frame=\nclass=gap-inner\n\ntext=a\nvalue=# A\n").tree.node("a")?.markdown)
    }

    func testATextTakesNoOtherVariantAndNoCountdownWithIt() {
        XCTAssertEqual(FrameCheck(text: "frame=\nclass=gap-inner\n\ntext=a\nvariant=ring\nvalue=A\n").partFaults, ["the text a has an unknown variant: ring. Use markdown"])
        XCTAssertEqual(FrameCheck(text: "frame=\nclass=gap-inner\n\ntext=a\nvariant=markdown\nuntil=2030-01-01T00:00:00Z\n").partFaults, ["the text a has variant=markdown and until. A countdown takes no variant"])
    }

    func testQuotesCodeAndTablesAreBlocksOfTheirOwn() {
        XCTAssertEqual(shown("> A note\n> that wraps.\n\n```sh\nsh clock.sh\n  --zone Tokyo\n```\n\n| Key | Does |\n|---|---|\n| ⌘K | `menu` |"), [
            "> A note that wraps.", "code sh clock.sh\n  --zone Tokyo", "table Key,Does | ⌘K,menu"
        ])
    }

    func testAPictureOnItsOwnLineIsMediaFoundBesideTheReadme() {
        XCTAssertEqual(shown("![The sheet](shot.png)\n![](demo.mov)\n\n![Web](https://example.com/a.jpg)\n\nSee ![x](a.png) here."), [
            "media /spots/clock.spot/shot.png The sheet", "media /spots/clock.spot/demo.mov ", "media https://example.com/a.jpg Web", "text See x here."
        ])
    }

    func testThePageLeavesOutAFirstHeadingThatRepeatsTheSpotsName() {
        XCTAssertEqual(shown(Readme("# Clock\n\nTells the time.", in: folder).blocks(under: "Clock")), ["text Tells the time."])
        XCTAssertEqual(shown(Readme("# Clock\n\n---", in: folder).blocks(under: "Clock")), ["rule"])
        XCTAssertEqual(shown(Readme("# Timer\n\nTells.", in: folder).blocks(under: "Clock")), ["text h1 Timer | Tells."])
    }

    func testInlineCodeNeverBreaksAcrossLines() throws {
        guard case .text(let paragraphs)? = Readme("Run `claude -p /usage` or `a-b` here.", in: folder).blocks.first, let text = paragraphs.first?.text else { return XCTFail("No text") }
        XCTAssertEqual(String(text.characters), "Run claude\u{00A0}-\u{2060}p\u{00A0}/usage or a-\u{2060}b here.")
        let code = text.runs.filter { $0.inlinePresentationIntent?.contains(.code) == true }.map { String(text[$0.range].characters) }
        XCTAssertEqual(code, ["claude\u{00A0}-\u{2060}p\u{00A0}/usage", "a-\u{2060}b"])
    }
}
