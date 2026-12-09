import XCTest
@testable import OpenspotCore

final class FrameSyntaxTests: XCTestCase {
    func testEachLineHasItsRoleAndTheRangesOfItsKeyAndValue() {
        let text = "frame=\nclass=gap-inner\n\ntext=a\nvalue=Café\n---\nnote\n"
        let lines = FrameSyntax.lines(in: text)
        let words = { (range: NSRange?) in range.map { (text as NSString).substring(with: $0) } }

        XCTAssertEqual(lines.map(\.role), [.head, .key, .blank, .head, .key, .end, .head, .blank])
        XCTAssertEqual(lines.map { words($0.key) }, ["frame", "class", nil, "text", "value", nil, nil, nil])
        XCTAssertEqual(lines.map { words($0.value) }, ["", "gap-inner", nil, "a", "Café", nil, nil, nil])
        XCTAssertEqual(lines.map(\.number), [1, 2, 3, 4, 5, 6, 7, 8])
    }

    func testACarriageReturnBeforeTheEndOfALineIsNoPartOfIt() {
        let lines = FrameSyntax.lines(in: "text=a\r\n\r\n---\r\n")

        XCTAssertEqual(lines.map(\.role), [.head, .blank, .end, .blank])
    }
}
