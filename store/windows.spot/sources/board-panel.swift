import AppKit

/// A panel that takes keys without making its app active, so the front app and its window stay in front.
final class BoardPanel: NSPanel {
    var press: (NSEvent) -> Bool = { _ in false }

    override var canBecomeKey: Bool { true }

    override func keyDown(with event: NSEvent) {
        if !press(event) { super.keyDown(with: event) }
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        event.type == .keyDown && press(event) || super.performKeyEquivalent(with: event)
    }

    /// Keeps the arrow over the panel, as the front app stays active and would show its own cursor, such as a caret.
    override func sendEvent(_ event: NSEvent) {
        if [.mouseMoved, .mouseEntered, .leftMouseDown, .leftMouseDragged, .leftMouseUp].contains(event.type) { NSCursor.arrow.set() }
        super.sendEvent(event)
    }

    override func mouseMoved(with event: NSEvent) {}
}
