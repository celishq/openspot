import XCTest
@testable import OpenspotCore

final class CardPaddingTests: XCTestCase {
    private let side = SpotTokens.padding + SpotTokens.glyphInset

    private func padding(_ classes: String, on size: SpotSize) -> [Style.Edge: CGFloat] {
        let style = Style(classes: classes).resolved(for: Style.Variant.card(size)).padded(by: Style.cardPadding(for: size))
        return style.padding.mapValues { $0.points(of: 0) }
    }

    func testAFrameWithNoPaddingStartsInLineWithTheIconOfTheField() {
        for size in SpotSize.all where size != .small {
            XCTAssertEqual(padding("gap-inner", on: size), [.top: SpotTokens.padding, .bottom: SpotTokens.padding, .left: side, .right: side], size.name)
        }
    }

    func testASmallCardKeepsTheSamePaddingAtEachEdge() {
        let small = SpotTokens.controlPadding

        XCTAssertEqual(padding("", on: .small), [.top: small, .bottom: small, .left: small, .right: small])
    }

    func testThePaddingOfAFrameReplacesOnlyTheEdgesItNames() {
        XCTAssertEqual(padding("card:px-0", on: .large), [.top: SpotTokens.padding, .bottom: SpotTokens.padding, .left: 0, .right: 0])
        XCTAssertEqual(padding("card:pt-2", on: .large), [.top: 8, .bottom: SpotTokens.padding, .left: side, .right: side])
        XCTAssertEqual(padding("p-0", on: .strip), [.top: 0, .bottom: 0, .left: 0, .right: 0])
    }

    func testAFrameReplacesItsPaddingOnOneSizeAlone() {
        XCTAssertEqual(padding("large:px-0", on: .large)[.left], 0)
        XCTAssertEqual(padding("large:px-0", on: .strip)[.left], side)
    }

    func testAPinnedLayerReachesEachEdgeOfTheCardPastItsPadding() {
        for size in SpotSize.all {
            let card = CGRect(x: 0, y: 0, width: SpotTokens.width(columns: size.columns), height: SpotTokens.height(rows: size.rows))
            let style = Style(classes: "relative").padded(by: Style.cardPadding(for: size))
            let edge = { (edge: Style.Edge) in style.padding[edge]?.points(of: 0) ?? 0 }
            let layer = BoxLayout.Child(style: Style(classes: "absolute inset-0")) { _, _ in .zero }
            let placed = BoxLayout(style: style).place([layer], width: card.width - edge(.left) - edge(.right), height: card.height - edge(.top) - edge(.bottom))

            XCTAssertEqual(placed.frames[0].offsetBy(dx: edge(.left), dy: edge(.top)), card, size.name)
        }
    }
}
