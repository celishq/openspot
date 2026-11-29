import XCTest
@testable import OpenspotCore

final class AttachmentCardTests: XCTestCase {
    func testTheCardCornerWrapsTheIconCornerByTheInset() {
        XCTAssertEqual(SpotTokens.attachmentCardRadius, SpotTokens.attachmentIconRadius + SpotTokens.attachmentInset, accuracy: 0.001)
    }

    func testTheIconCornerIsTheCornerOfAMacIconBody() {
        XCTAssertEqual(SpotTokens.attachmentIconRadius, SpotTokens.attachmentIcon * IconBody.corner, accuracy: 0.001)
    }

    func testTheKindBadgeHidesTheIconUnderItInEachTheme() {
        for colours in [Theme.Colours().dark, Theme.Colours().light] {
            guard case .hex(let face) = colours.attachmentBadgeFace else { return XCTFail("the badge face is not a colour") }
            XCTAssertEqual(face.alpha, 1)
        }
    }
}
