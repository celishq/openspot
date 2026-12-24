import AppKit
import Observation

@MainActor @Observable
final class DesktopHover: NSObject {
    private(set) var isPointed = false

    func watch(_ view: NSView) {
        view.addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
    }

    @objc(mouseEntered:) func mouseEntered(with event: NSEvent) {
        isPointed = true
    }

    @objc(mouseExited:) func mouseExited(with event: NSEvent) {
        isPointed = false
    }
}
