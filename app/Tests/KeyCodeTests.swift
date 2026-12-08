import XCTest
@testable import OpenspotCore

final class KeyCodeTests: XCTestCase {
    func testALetterOrADigitHasItsKeyCodeAndAnythingElseIsNotAKey() {
        let cases: [(name: String, code: UInt32?)] = [("d", 2), ("D", 2), ("0", 29), ("ctrl+d", nil), ("", nil), ("é", nil)]

        for (name, code) in cases {
            XCTAssertEqual(KeyCode(name: name)?.code, code, name)
        }
        XCTAssertEqual(KeyCode(name: "D")?.name, "d")
    }
}
