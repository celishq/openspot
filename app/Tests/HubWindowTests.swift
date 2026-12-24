import AppKit
import SwiftUI
import XCTest
@testable import OpenspotCore

@MainActor
final class HubWindowTests: PanelCase {
    private func window(_ content: some View = Text("Page")) -> HubWindow {
        let window = HubWindow(model: model, remembers: false, content: content)
        addTeardownBlock { @MainActor in window.close() }
        return window
    }

    func testTheHubOpensWithTheInsertionPointInNoField() {
        let window = window(NavigationSplitView { Text("List") } detail: { Form { TextField("Alias", text: .constant("")) } })
        window.prepare()
        window.setFrameOrigin(NSPoint(x: -20000, y: -20000))

        window.makeKeyAndOrderFront(nil)
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.5))

        XCTAssertFalse(window.firstResponder is NSText)
    }

    func testTheHubsWindowAnswersTheMessagesThatAppKitSendsItsDelegate() throws {
        let window = window()
        let delegate = try XCTUnwrap(window.delegate)

        XCTAssertIdentical(delegate.windowWillReturnUndoManager?(window), model.settingsBook.undo)
        for name in ["windowDidBecomeKey:", "windowDidResignKey:", "windowDidResize:", "windowDidMove:", "windowShouldClose:", "windowWillClose:"] {
            XCTAssertTrue(delegate.responds(to: Selector(name)), name)
        }
    }

    func testClosingTheWindowClosesTheHubFirst() async throws {
        await model.reload()
        model.openHub()
        let delegate = try XCTUnwrap(window().delegate)

        XCTAssertEqual(delegate.windowShouldClose?(NSWindow()), false)
        XCTAssertFalse(model.isHubOpen)
    }
}
