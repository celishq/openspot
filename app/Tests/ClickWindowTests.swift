import XCTest
@testable import OpenspotCore

@MainActor
final class ClickWindowTests: XCTestCase {
    private final class FakeWindow: ClickWindow {
        var ignoresMouseEvents = false
    }

    private let window = FakeWindow()

    func testAWindowThatOpensWithThePointerOutsideItsAreaPassesClicks() {
        XCTAssertTrue(window.takeClicks(false))
        XCTAssertTrue(window.ignoresMouseEvents)
    }

    func testAWindowPassesClicksAgainAfterAnythingElseMadeItTakeThem() {
        window.takeClicks(false)
        window.ignoresMouseEvents = false

        XCTAssertTrue(window.takeClicks(false))
        XCTAssertTrue(window.ignoresMouseEvents)
    }

    func testOnlyACrossingOfTheEdgeIsAChange() {
        window.takeClicks(false)

        XCTAssertFalse(window.takeClicks(false))
        XCTAssertTrue(window.takeClicks(true))
        XCTAssertFalse(window.ignoresMouseEvents)
        XCTAssertFalse(window.takeClicks(true))
    }
}
