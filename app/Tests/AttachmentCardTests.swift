import XCTest
@testable import OpenspotCore

final class AttachmentCardTests: XCTestCase {
    func testTheKindBadgeHidesTheIconUnderItInEachTheme() {
        for colours in [Theme.Colours().dark, Theme.Colours().light] {
            guard case .hex(let face) = colours.badgeFace else { return XCTFail("the badge face is not a colour") }
            XCTAssertEqual(face.alpha, 1)
        }
    }
}
