import AppKit

/// The hand on a sheet: a press anywhere moves it once the pointer has clearly pulled, and is a click until then. A press
/// on the words the caret is in selects them.
@MainActor
final class SheetPull {
    private unowned let window: SheetWindow
    /// Where the button went down, while the press may still become a pull.
    private var pressed: CGPoint?

    init(of window: SheetWindow) { self.window = window }

    /// Whether the event is one of the hand, and so goes no further.
    func takes(_ event: NSEvent) -> Bool {
        switch event.type {
        case .leftMouseDown:
            press(event)
            return true
        case .leftMouseDragged where pressed != nil:
            pull(event)
            return true
        case .leftMouseUp:
            pressed = nil
            return false
        default: return false
        }
    }

    private func press(_ down: NSEvent) {
        pressed = nil
        let hit = window.contentView?.hitTest(down.locationInWindow)
        if isWritten(at: down.locationInWindow) {
            window.pass(down)
        } else if hit is NSTextField || hit is NSTextView {
            pressWords(down)
        } else {
            if !window.isKeyWindow { window.write() }
            pressed = NSEvent.mouseLocation
            window.pass(down)
        }
    }

    /// A field follows the pointer by itself from the press on, so it gets the press only once it is a click.
    private func pressWords(_ down: NSEvent) {
        let start = NSEvent.mouseLocation
        while let next = window.nextEvent(matching: [.leftMouseDragged, .leftMouseUp]) {
            guard next.type == .leftMouseDragged else {
                window.postEvent(next, atStart: true)
                break
            }
            if isPull(from: start) { return follow(from: start) }
        }
        if !window.isKeyWindow { window.write() }
        window.pass(down)
    }

    /// A pull takes the press back from the button under it, which hears the pointer come up far away.
    private func pull(_ event: NSEvent) {
        guard let start = pressed, isPull(from: start) else { return }
        pressed = nil
        if let up = NSEvent.mouseEvent(with: .leftMouseUp, location: CGPoint(x: -9999, y: -9999), modifierFlags: [], timestamp: event.timestamp, windowNumber: window.windowNumber, context: nil, eventNumber: event.eventNumber, clickCount: 1, pressure: 0) {
            window.pass(up)
        }
        follow(from: start)
    }

    private func isPull(from start: CGPoint) -> Bool {
        let at = NSEvent.mouseLocation
        return hypot(at.x - start.x, at.y - start.y) > 4
    }

    /// Follows the pointer until the button comes up, over every window and up to the edges of the screen.
    private func follow(from start: CGPoint) {
        let first = window.corner, size = window.paper.size, screens = NSScreen.screens.map(\.visibleFrame)
        window.level = .floating
        window.orderFrontRegardless()
        while true {
            let at = NSEvent.mouseLocation
            window.put(at: Spread.kept(CGPoint(x: first.x + at.x - start.x, y: first.y + at.y - start.y), size: size, on: screens, by: at))
            guard let next = window.nextEvent(matching: [.leftMouseDragged, .leftMouseUp]), next.type == .leftMouseDragged else { break }
        }
        window.state.tell(.moved)
    }

    private func isWritten(at point: CGPoint) -> Bool {
        guard window.isKeyWindow, let text = window.firstResponder as? NSTextView else { return false }
        return text.visibleRect.contains(text.convert(point, from: nil))
    }
}
