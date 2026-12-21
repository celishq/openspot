import XCTest
@testable import OpenspotCore

final class CardReachTests: XCTestCase {
    private func reach(of box: String, in frame: String, on size: SpotSize = .wide) -> CGFloat {
        let tree = Frame(text: "frame=\nclass=gap-inner\n\n" + frame).tree
        guard let node = tree.node(box) else { return -1 }
        return tree.cardReach(of: node, in: Style.Variant.card(size))
    }

    private let buttons = "box=buttons\n\nbutton=cancel\nparent=buttons\nclass=grow\ntitle=Cancel\n\nbutton=deploy\nparent=buttons\nclass=grow bg-accent\ntitle=Deploy\n"

    func testARowOfFilledButtonsReachesTheSidesOfTheCardToItsPlainPadding() {
        let end = Style.cardPadding(for: .wide)[.bottom]?.points(of: 0) ?? 0
        let side = Style.cardPadding(for: .wide)[.left]?.points(of: 0) ?? 0

        XCTAssertEqual(side - reach(of: "buttons", in: buttons), end)
    }

    func testABoxThatHoldsWordsBesideAButtonKeepsTheGlyphInset() {
        XCTAssertEqual(reach(of: "row", in: "box=row\n\ntext=words\nparent=row\nvalue=Hi\n\nbutton=go\nparent=row\nclass=bg-accent\ntitle=Go\n"), 0)
        XCTAssertEqual(reach(of: "row", in: "box=row\n\nbutton=go\nparent=row\ntitle=Go\n"), 0)
    }

    func testFilledButtonsOnASmallCardOrASheetKeepTheirPadding() {
        XCTAssertEqual(reach(of: "buttons", in: buttons, on: .small), 0)
        let tree = Frame(text: "frame=\nclass=gap-inner\n\n" + buttons).tree
        XCTAssertEqual(tree.node("buttons").map { tree.cardReach(of: $0, in: [.sheet]) }, 0)
    }
}
