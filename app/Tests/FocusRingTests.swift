import XCTest
@testable import OpenspotCore

final class FocusRingTests: XCTestCase {
    private let frame = Frame(text: """
    frame=
    class=gap-inner

    button=chip
    title=Forget
    class=rounded-full

    button=swap
    icon=arrow.up.arrow.down
    class=rounded-full

    button=plain
    title=Join

    button=row
    title=Open
    class=bg-transparent

    number=gauge
    title=CPU
    value=44
    variant=ring
    selectable=true

    number=tiled
    value=44
    selectable=true
    class=bg-tile

    number=bare
    value=44
    selectable=true
    class=bg-transparent

    """)

    private func ring(of id: String) throws -> FocusRing {
        let part = try XCTUnwrap(frame.parts.first { $0.id == id })
        return FocusRing(part: part, look: frame.tree.look(of: id), surface: .sheet)
    }

    func testTheRingOfARoundedFullButtonWithWordsOrAnIconIsACapsuleWithTheSameGapAllRound() throws {
        let gap = SpotTokens.focusGap

        for id in ["chip", "swap"] {
            XCTAssertEqual(try ring(of: id), FocusRing(edge: SurfaceEdge(radius: .infinity), outset: CGSize(width: gap, height: gap), hugsControl: true), id)
        }
    }

    func testAPlainButtonAndARowKeepTheirRings() throws {
        let gap = SpotTokens.focusGap

        XCTAssertEqual(try ring(of: "plain"), FocusRing(edge: SurfaceEdge.sheet.inner(by: SpotTokens.padding - gap), outset: CGSize(width: gap, height: gap)))
        XCTAssertEqual(try ring(of: "row"), FocusRing(edge: SurfaceEdge.sheet.inner(), outset: CGSize(width: SpotTokens.controlPadding, height: 0)))
    }

    func testTheRingOfANumberFollowsItsTile() throws {
        XCTAssertEqual(try ring(of: "gauge"), FocusRing(edge: SurfaceEdge.sheet.inner(), outset: .zero, hugsControl: true))
        XCTAssertEqual(try ring(of: "tiled"), try ring(of: "gauge"))
        XCTAssertEqual(try ring(of: "bare"), try ring(of: "row"))
    }

    func testTheRingOfAFilledBlockIsItsOwnShapeGrownByTheGapOnEachSide() {
        let gap = SpotTokens.focusGap

        for corner in ["", "rounded-inner", "rounded-card", "rounded-full"] {
            let style = Style(classes: "bg-tile \(corner)")
            let shape = style.edge(on: .sheet)
            let ring = FocusRing(style: style, surface: .sheet)

            XCTAssertEqual(ring?.edge.radius, shape.radius + gap, corner)
            XCTAssertEqual(ring?.outset, CGSize(width: gap, height: gap), corner)
        }
        XCTAssertNil(FocusRing(style: Style(classes: "p-2"), surface: .sheet))
        XCTAssertNil(FocusRing(style: Style(classes: "bg-transparent"), surface: .sheet))
    }

    func testAPressAreaTakesTheCornerOfItsButtonAndThatOfAControlWhereItHasNone() throws {
        let tree = Frame(text: """
        frame=

        button=filled
        class=bg-tile rounded-full

        button=clear
        class=rounded-full

        button=square
        class=bg-tile

        button=bare
        class=px-1.5

        """).tree
        let edge = { (id: String) in try XCTUnwrap(tree.node(id)).style.resolved(for: []).pressEdge(on: .sheet) }

        XCTAssertEqual(try edge("filled"), SurfaceEdge(radius: .infinity))
        XCTAssertEqual(try edge("clear"), SurfaceEdge(radius: .infinity))
        XCTAssertEqual(try edge("square"), SurfaceEdge(radius: 0))
        XCTAssertEqual(try edge("bare"), SurfaceEdge.sheet.inner())
    }
}
