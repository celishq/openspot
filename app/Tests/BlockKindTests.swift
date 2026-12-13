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

    func testEachUnknownKeyOfABlockIsAFault() {
        let cases: [(text: String, faults: [String])] = [
            ("frame=\nclass=gap-inner\n\ntext=m\nvalue=1\ntint=green\n", ["the part m has an unknown key: tint"]),
            ("field=find\nvariant=search\nfilter=spot\n\nitem=b\ntitle=B\n", ["the part find has an unknown key: filter"]),
            ("frame=\nclass=gap-inner\n\nbutton=a\ntitle=A\nlook=strong\nalign=right\n", ["the part a has an unknown key: look", "the part a has an unknown key: align"]),
            ("frame=\nclass=gap-inner\n\nnumber=n\nvalue=1\nmax=2\nchart=ring\n", ["the part n has an unknown key: chart"]),
            ("frame=\nclass=gap-inner\n\nnumber=battery\nvalue=84\nmax=100\nlook=bar\n", ["the part battery has an unknown key: look"]),
            ("frame=\nclass=gap-inner\n\nbox=head\nclass=flex-row\nglow=1\n\ntext=name\nparent=head\nvalue=Home\n", ["the part head has an unknown key: glow"]),
            ("box=list\nrole=list\nglow=1\n\nitem=a\nparent=list\ntitle=A\n", ["the part list has an unknown key: glow"]),
            ("frame=\nhotkeys=true\n\nitem=a\ntitle=A\n", ["the root has an unknown key: hotkeys"]),
            ("frame=\nmain=gone\n\nbutton=go\ntitle=Go\n", ["the root has an unknown key: main"]),
            ("frame=\ngrid.wide=a\n\nitem=a\ntitle=A\n", ["the root has an unknown key: grid.wide"]),
            ("frame=\ngrid=a\n\nitem=a\ntitle=A\n", ["the root has an unknown key: grid"])
        ]
        for (text, faults) in cases {
            XCTAssertEqual(FrameCheck(text: text).partFaults, faults, text)
        }
    }
}
