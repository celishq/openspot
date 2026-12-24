import AppKit
import SwiftUI
import XCTest

@MainActor
final class SpotFieldAreaTests: XCTestCase {
    private static let side: CGFloat = 60

    private final class Mark: NSView {}

    private struct Under: NSViewRepresentable {
        func makeNSView(context: Context) -> Mark { Mark() }
        func updateNSView(_ view: Mark, context: Context) {}
    }

    private func viewTakingAClick(underAreaThatIsOn isOn: Bool) -> NSView? {
        let host = NSHostingView(rootView: ZStack(alignment: .topLeading) {
            Under().frame(width: Self.side, height: Self.side)
            SpotFieldArea(rect: CGRect(x: 0, y: 0, width: Self.side, height: Self.side), isOn: isOn) { _ in }
        })
        host.frame = NSRect(x: 0, y: 0, width: Self.side, height: Self.side)
        let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        addTeardownBlock { @MainActor in window.close() }
        host.layoutSubtreeIfNeeded()
        return host.hitTest(NSPoint(x: Self.side / 2, y: Self.side / 2))
    }

    func testAnAreaThatIsOffLetsAClickReachWhatLiesUnderIt() {
        XCTAssertTrue(viewTakingAClick(underAreaThatIsOn: false) is Mark)
    }

    func testAnAreaThatIsOnTakesTheClick() {
        XCTAssertFalse(viewTakingAClick(underAreaThatIsOn: true) is Mark)
    }
}
