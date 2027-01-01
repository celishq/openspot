import XCTest
@testable import OpenspotCore

final class SheetFootTests: XCTestCase {
    private let customer = """
    frame=

    box=all
    role=list

    item=lamp
    parent=all
    title=Lamp

    button=refund
    title=Refund…
    scope=item

    button=refund-last
    title=Refund Last Order…
    scope=spot
    pin=bottom
    close=false

    button=delete
    title=Delete Account…
    scope=spot
    pin=bottom
    destructive=true
    """

    private func frame(_ text: String) -> Frame {
        Frame(text: text.placed)
    }

    func testTheSpotsPinnedButtonsStandUnderTheRowsAndStayInTheMenu() {
        let frame = frame(customer)

        XCTAssertEqual(SheetParts(output: frame).parts.map(\.label), ["Refund Last Order…", "Delete Account…"])
        XCTAssertEqual(SheetParts(output: frame).parts.map(\.isDestructive), [false, true])
        XCTAssertEqual(frame.items.map(\.run), ["lamp"])
        XCTAssertEqual(frame.actions.map(\.id), ["refund", "refund-last", "delete"])
        XCTAssertEqual(frame.unknownKeys, [])
        XCTAssertEqual(frame.search, self.frame(customer.replacingOccurrences(of: "pin=bottom\n", with: "")).search)
    }

    func testAButtonAtTheFootIsSelectedOnlyByAnArrow() {
        var parts = SheetParts(output: frame(customer))

        XCTAssertNil(parts.selectedPart)
        XCTAssertTrue(parts.leaveRows())
        XCTAssertEqual(parts.selectedPart?.id, "refund-last")
    }

    func testNoButtonIsSelectedWhileTheRowsAreMissing() {
        XCTAssertNil(SheetParts(output: frame(customer.replacingOccurrences(of: "item=lamp\nparent=all\ntitle=Lamp\n", with: ""))).selectedPart)
    }

    func testAPageWithNoLayoutHasTheSameFoot() {
        let frame = Frame(text: "frame=\n\nitem=a\n\nbutton=b\ntitle=B\nscope=spot\npin=bottom\n")

        XCTAssertEqual(SheetParts(output: frame).parts.map(\.id), ["b"])
        XCTAssertEqual(frame.items.map(\.run), ["a"])
        XCTAssertNil(SheetParts(output: frame).selectedPart)
    }

    func testADestructiveButtonSaysSoInTheMenu() {
        XCTAssertEqual(frame(customer).actions.map(\.isDestructive), [false, false, true])
    }

    func testAPageWithNoPinnedButtonHasNoFoot() {
        XCTAssertFalse(SheetParts(output: Frame(text: "frame=\n\nitem=a\n\nbutton=b\ntitle=B\nscope=spot\n")).holdsParts)
    }
}
