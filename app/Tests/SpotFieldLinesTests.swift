import AppKit
import XCTest

@MainActor
final class SpotFieldLinesTests: XCTestCase {
    private let font = NSFont.systemFont(ofSize: 22)

    func testALoneLastWordStaysAloneAsInTheField() {
        let parts = SpotFieldLines.broken(["оплатить ситу сегодня в 19 ", "/remi", ""], width: 300, font: font)
        XCTAssertEqual(parts, ["оплатить ситу сегодня в 19 ", "/\nremi", ""])
    }

    func testABreakAtTheStartOfAPartOpensItsLine() {
        let parts = SpotFieldLines.broken(["оплатить ситу сегодня в 19 /", "remi", " later"], width: 300, font: font)
        XCTAssertEqual(parts, ["оплатить ситу сегодня в 19 /", "\nremi", " later"])
    }

    func testTextThatFitsKeepsOneLine() {
        XCTAssertEqual(SpotFieldLines.broken(["pay ", "/remi"], width: 300, font: font), ["pay ", "/remi"])
    }
}
