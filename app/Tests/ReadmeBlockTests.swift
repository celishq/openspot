import XCTest
@testable import OpenspotCore

final class ReadmeBlockTests: XCTestCase {
    private let folder = URL(fileURLWithPath: "/spots/clock.spot")

    private func shown(_ text: String) -> [String] {
        shown(Readme(text, in: folder).blocks)
    }

    private func shown(_ blocks: [ReadmeBlock]) -> [String] {
        blocks.map { block in
            switch block {
            case .text(let paragraphs): "text " + paragraphs.map { "\($0.level.map { "h\($0) " } ?? "")\(String($0.text.characters))" }.joined(separator: " | ")
            case .list(let items): "list " + items.map { "\($0.depth)\($0.marker) \(String($0.text.characters))" }.joined(separator: " | ")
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
