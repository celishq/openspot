import XCTest
@testable import OpenspotCore

final class BlockKindTests: XCTestCase {
    func testADottedKindThisOpenspotDoesNotKnowDrawsItsTitleAndDetail() throws {
        let check = FrameCheck(text: "frame=\nclass=gap-inner\n\nchart.line=sales\ntitle=Sales\ndetail=Up 4%\nvalue=1\nvalue=3\n".placed)
        let node = try XCTUnwrap(check.output.tree.node("sales"))

        XCTAssertEqual(node.kind, .text)
        XCTAssertEqual(node.block.value("title"), "Sales")
        XCTAssertEqual(node.block.value("detail"), "Up 4%")
        XCTAssertEqual(check.partFaults, ["the block sales has the kind chart.line, which this Openspot doesn't know. It draws its title and detail"])
    }

    func testEachOfTheNineKindsIsReadByItsWordAndItsKeys() throws {
        func kind(_ text: String) throws -> String? {
            let block = try XCTUnwrap(TextBlock.blocks(in: text).first)
            return (BlockKind.holder(of: block) ?? BlockKind.of(block, in: BlockKind.all))?.name
        }

        XCTAssertEqual(try kind("box=a\nrole=list\n"), "items")
        XCTAssertEqual(try kind("box=a\nrole=peek\n"), "peek")
        XCTAssertEqual(try kind("field=a\ntype=bool\n"), "switch")
        XCTAssertEqual(try kind("field=a\ntype=choice\n"), "choice")
        XCTAssertEqual(try kind("field=a\ntype=[choice]\n"), "choice")
        XCTAssertEqual(try kind("field=a\ntype=shortcut\n"), "hotkey")
        XCTAssertEqual(try kind("field=a\ntype=number\nvariant=slider\n"), "slider")
        XCTAssertEqual(try kind("field=a\n"), "field")
        XCTAssertEqual(try kind("number=a\nvariant=series\n"), "series")
        XCTAssertEqual(try kind("number=a\nvariant=ring\n"), "number")
        XCTAssertEqual(try kind("picture=a\nvalue=star\n"), "picture")
        XCTAssertEqual(Set(BlockKind.words), ["box", "item", "text", "number", "picture", "button", "field", "option"])
    }
}
