import XCTest
@testable import OpenspotCore

final class LookTabTests: XCTestCase {
    func testThePanelHasEveryTabAndACardHasNoShapeAndNoSpots() {
        XCTAssertEqual(LookTab.tabs(of: .panel), [.picture, .material, .colours, .stickers, .shape, .spots])
        XCTAssertEqual(LookTab.tabs(of: .card("openspot/timeline")), [.picture, .material, .colours, .stickers])
    }
}
