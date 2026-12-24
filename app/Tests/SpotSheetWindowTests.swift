import AppKit
import ObjectiveC
import SwiftUI
import XCTest
@testable import OpenspotCore

@MainActor
final class SpotSheetWindowTests: XCTestCase {
    private nonisolated(unsafe) static var layouts = 0

    private func countLayouts(of view: NSView) throws {
        let kind: AnyClass = type(of: view)
        var count: UInt32 = 0
        let methods = try XCTUnwrap(class_copyMethodList(kind, &count))
        defer { free(methods) }
        let own = (0..<Int(count)).map { methods[$0] }.first { method_getName($0) == #selector(NSView.layout) }
        let method = try XCTUnwrap(own, "the content view lays itself out")
        typealias Layout = @convention(c) (AnyObject, Selector) -> Void
        let original = unsafeBitCast(method_getImplementation(method), to: Layout.self)
        let counted: @convention(block) (AnyObject) -> Void = { view in
            Self.layouts += 1
            original(view, #selector(NSView.layout))
        }
        let before = method_setImplementation(method, imp_implementationWithBlock(counted))
        addTeardownBlock { @MainActor in method_setImplementation(method, before) }
    }

    func testAHubWindowLaysOutItsContentAtItsFinalSizeBeforeItIsOrderedIn() throws {
        let content = NavigationSplitView { Text("List").toolbar { ToolbarItem { Button("Act") {} } } } detail: { Text("Page") }
        let window = SpotSheetWindow.make(remembers: false, title: "Hub", name: "layout-test", bridges: true, content: content)
        addTeardownBlock { @MainActor in window.close() }
        let view = try XCTUnwrap(window.contentView)
        try countLayouts(of: view)
        Self.layouts = 0
        let first = window.contentLayoutRect

        window.prepare()
        let laid = Self.layouts
        view.layoutSubtreeIfNeeded()

        XCTAssertGreaterThan(laid, 0)
        XCTAssertEqual(Self.layouts, laid)
        XCTAssertEqual(window.contentLayoutRect, first)
    }

    func testAWindowThatStartsUnfocusedPutsTheInsertionPointInNoField() throws {
        let content = NavigationSplitView { Text("List") } detail: { Form { TextField("Alias", text: .constant("")) } }
        let window = SpotSheetWindow.make(remembers: false, title: "Hub", name: "focus-test", bridges: true, startsFocused: false, content: content)
        addTeardownBlock { @MainActor in window.close() }
        window.prepare()
        window.setFrameOrigin(NSPoint(x: -20000, y: -20000))

        window.makeKeyAndOrderFront(nil)
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.5))

        XCTAssertFalse(window.firstResponder is NSText, "\(String(describing: window.firstResponder))")
    }
}
