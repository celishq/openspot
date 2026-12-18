import XCTest
@testable import OpenspotCore

final class OpenWindowsTests: XCTestCase {
    private func signal(_ change: WindowChange) -> AppSignal? {
        var windows = OpenWindows()
        return windows.take(change)
    }

    func testANewWindowAndAWindowThatClosesGiveTheirEventWithTheApp() {
        XCTAssertEqual(signal(.opened(1, .window, app: "a.one", isNew: true)), .named("openspot.window.open", value: "a.one"))
        XCTAssertEqual(signal(.closed(1, .window, app: "a.one")), .named("openspot.window.close", value: "a.one"))
    }

    func testAWindowThatWasOpenBeforeTheWatchGivesNoOpenEvent() {
        XCTAssertNil(signal(.opened(1, .window, app: "a.one", isNew: false)))
    }

    func testAPanelAndAWindowOfAnUnclearKindGiveNoEvent() {
        for kind in [WindowKind.other, .unclear] {
            XCTAssertNil(signal(.opened(1, kind, app: "a.one", isNew: true)))
            XCTAssertNil(signal(.closed(1, kind, app: "a.one")))
        }
    }
}
