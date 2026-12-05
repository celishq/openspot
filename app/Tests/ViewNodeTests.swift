import XCTest
@testable import OpenspotCore

final class ViewNodeTests: XCTestCase {
    func testANodeKeepsItsStyleOutsideItself() {
        XCTAssertLessThanOrEqual(MemoryLayout<ViewNode>.stride, 528, "a node is \(MemoryLayout<ViewNode>.stride) bytes")
    }

    func testNodesOfOneClassKeepEachTheirOwnGrowth() {
        let tree = Frame(text: """
        frame=
        class=gap-3

        text=one
        title=One
        class=text-accent

        text=two
        title=Two
        class=text-accent grow

        text=three
        title=Three
        class=text-accent
        """).tree

        XCTAssertEqual(tree.node("one")?.style, tree.node("three")?.style)
        XCTAssertEqual(tree.node("one")?.style.ink, .accent)
        XCTAssertEqual(tree.node("two")?.style.ink, .accent)
        XCTAssertNil(tree.node("one")?.style.grows)
        XCTAssertEqual(tree.node("two")?.style.grows, true)
    }

    func testAMultilineFieldGrowsUnlessItHasAHeightOrIsPlaced() {
        let tree = Frame(text: "frame=\nclass=gap-3\n\nfield=a\nvariant=multiline\n\nfield=b\nvariant=multiline\nclass=h-20\n\nfield=c\nvariant=multiline\nclass=absolute inset-0\n").tree

        XCTAssertEqual(["a", "b", "c"].map { tree.node($0)?.style.grows }, [true, nil, nil])
    }

    func testAColourIsTheBlocksOwnAndEachBlockInsideTakesTheNearestOne() {
        let tree = Frame(text: """
        frame=
        class=gap-3

        box=event
        color=#1BADF8
        class=bg-current/15

        box=bar
        parent=event

        text=title
        parent=event
        title=Standup

        text=other
        parent=event
        title=Lunch
        color=#63DA38

        field=tick
        type=bool
        title=Call mom
        variant=tick
        color=#FF9500

        field=swatch
        type=choice
        variant=swatches
        color=#e8c07d
        color=#e8edf7

        text=plain
        title=Plain
        """).tree

        XCTAssertEqual(tree.color(of: "event"), .hex(0x1BADF8))
        XCTAssertEqual(tree.color(of: "bar"), .hex(0x1BADF8))
        XCTAssertEqual(tree.color(of: "title"), .hex(0x1BADF8))
        XCTAssertEqual(tree.color(of: "other"), .hex(0x63DA38))
        XCTAssertEqual(tree.color(of: "tick"), .hex(0xFF9500))
        XCTAssertNil(tree.color(of: "swatch"))
        XCTAssertNil(tree.color(of: "plain"))
        XCTAssertEqual(tree.faults, [])
    }
}
