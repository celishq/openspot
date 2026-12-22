import AppKit
import SwiftUI

/// The window of one sheet. It lies on the desktop, over the icons and under every window, and comes in front only while
/// the person writes in it.
final class SheetPanel: NSPanel {
    static let desktop = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)

    let page: Page
    /// Whether it lies where it belongs, so that its moves are the person's.
    var isPlaced = false
    /// Runs when the keys leave it.
    var left: () -> Void = {}
    /// Runs when the person has dragged it to another place.
    var moved: () -> Void = {}
    private var height: CGFloat = 0

    init(page: Page) {
        self.page = page
        super.init(contentRect: CGRect(x: 0, y: 0, width: 300, height: 300), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        // Set, even to its default, it makes the Mac give the whole window its clicks. Unset, a click on bare paper or a
        // box falls through to the app below.
        ignoresMouseEvents = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        level = Self.desktop
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        let host = SheetHost(rootView: SheetView(page: page) { [weak self] size in self?.fit(size) })
        host.sizingOptions = []
        contentView = host
        page.entered = { [weak self] in self?.putCaretAtEnd() }
        dress()
        fit(NSHostingView(rootView: SheetView(page: page).fixedSize()).fittingSize)
    }

    /// Whether the person asked to write in it. The Mac else gives the keys to a sheet when the process starts.
    private var takesKeys = false
    override var canBecomeKey: Bool { takesKeys }

    /// Comes in front and takes the keys.
    func write() {
        takesKeys = true
        makeKeyAndOrderFront(nil)
    }

    /// The paper itself, without the room for its shadow.
    var paper: CGRect { frame.insetBy(dx: SheetView.margin, dy: SheetView.margin) }

    func put(at corner: CGPoint) {
        setFrameTopLeftPoint(CGPoint(x: corner.x - SheetView.margin, y: corner.y + SheetView.margin))
    }

    var corner: CGPoint { CGPoint(x: paper.minX, y: paper.maxY) }

    /// Keeps where it lies now as its place.
    func keepPlace() { page.move(to: corner) }

    /// Paper keeps its dark ink when the Mac is dark.
    func dress() { appearance = page.look.isPaper ? NSAppearance(named: .aqua) : nil }

    /// Takes the size of its content and keeps its top. It grows at once and shrinks after the paper has.
    private func fit(_ size: CGSize) {
        height = size.height
        guard size.height <= frame.height, size.width <= frame.width, isVisible else { return resize(to: size) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            guard let self, height == size.height else { return }
            resize(to: size)
        }
    }

    private func resize(to size: CGSize) {
        guard size != frame.size, size.width > 0, size.height > 0 else { return }
        setFrame(held(CGRect(x: frame.minX, y: frame.maxY - size.height, width: size.width, height: size.height)), display: true)
        if isPlaced { keepPlace() }
    }

    /// A sheet that grew past the foot or the right side of its screen moves back onto it.
    private func held(_ next: CGRect) -> CGRect {
        guard isPlaced, let room = screen?.visibleFrame, next.width > frame.width || next.height > frame.height else { return next }
        var next = next
        let edge = SheetView.margin
        if next.height > frame.height, next.minY + edge < room.minY { next.origin.y = min(room.minY - edge, room.maxY + edge - next.height) }
        if next.width > frame.width, next.maxX - edge > room.maxX { next.origin.x = max(room.maxX + edge - next.width, room.minX - edge) }
        return next
    }

    override func becomeKey() {
        super.becomeKey()
        level = .floating
    }

    override func resignKey() {
        super.resignKey()
        takesKeys = false
        page.focus = nil
        page.tidy()
        left()
    }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, takes(event) { return }
        switch event.type {
        case .leftMouseDown: press(event)
        case .leftMouseDragged where pressed != nil: pull(event)
        default:
            if event.type == .leftMouseUp { pressed = nil }
            super.sendEvent(event)
        }
    }

    /// Where the button went down, while the press may still become a pull.
    private var pressed: CGPoint?

    /// A press anywhere on the sheet moves it once the pointer has clearly pulled, and is a click until then. A press on
    /// the words the caret is in selects them.
    private func press(_ down: NSEvent) {
        pressed = nil
        let hit = contentView?.hitTest(down.locationInWindow)
        if isWritten(at: down.locationInWindow) {
            super.sendEvent(down)
        } else if hit is NSTextField || hit is NSTextView {
            pressWords(down)
        } else {
            if !isKeyWindow { write() }
            pressed = NSEvent.mouseLocation
            super.sendEvent(down)
        }
    }

    /// A field follows the pointer by itself from the press on, so it gets the press only once it is a click.
    private func pressWords(_ down: NSEvent) {
        let start = NSEvent.mouseLocation
        while let next = nextEvent(matching: [.leftMouseDragged, .leftMouseUp]) {
            guard next.type == .leftMouseDragged else {
                postEvent(next, atStart: true)
                break
            }
            if isPull(from: start) { return follow(from: start) }
        }
        if !isKeyWindow { write() }
        super.sendEvent(down)
    }

    /// A pull takes the press back from the button under it, which hears the pointer come up far away.
    private func pull(_ event: NSEvent) {
        guard let start = pressed, isPull(from: start) else { return }
        pressed = nil
        if let up = NSEvent.mouseEvent(with: .leftMouseUp, location: CGPoint(x: -9999, y: -9999), modifierFlags: [], timestamp: event.timestamp, windowNumber: windowNumber, context: nil, eventNumber: event.eventNumber, clickCount: 1, pressure: 0) {
            super.sendEvent(up)
        }
        follow(from: start)
    }

    private func isPull(from start: CGPoint) -> Bool {
        let at = NSEvent.mouseLocation
        return hypot(at.x - start.x, at.y - start.y) > 4
    }

    /// Follows the pointer until the button comes up, over every window.
    private func follow(from start: CGPoint) {
        let first = frame.origin
        level = .floating
        orderFrontRegardless()
        while true {
            let at = NSEvent.mouseLocation
            setFrameOrigin(CGPoint(x: first.x + at.x - start.x, y: first.y + at.y - start.y))
            guard let next = nextEvent(matching: [.leftMouseDragged, .leftMouseUp]), next.type == .leftMouseDragged else { break }
        }
        moved()
    }

    private func isWritten(at point: CGPoint) -> Bool {
        guard isKeyWindow, let text = firstResponder as? NSTextView else { return false }
        return text.visibleRect.contains(text.convert(point, from: nil))
    }

    private func takes(_ event: NSEvent) -> Bool {
        guard event.modifierFlags.intersection([.command, .option, .control, .shift]).isEmpty else { return false }
        if (firstResponder as? NSTextView)?.hasMarkedText() == true { return false }
        switch event.keyCode {
        case 51: return page.backspace()
        case 53:
            leave()
            return true
        case 125: return caretIsAtEdge(-1) && page.step(1)
        case 126: return caretIsAtEdge(1) && page.step(-1)
        default: return false
        }
    }

    /// Gives the keys back to the front app, and lies down on the desktop.
    private func leave() {
        makeFirstResponder(nil)
        orderOut(nil)
        orderFrontRegardless()
    }

    /// The Mac selects all the words of a field that a key moves to, so the next letter would write over them.
    private func putCaretAtEnd() {
        guard let text = firstResponder as? NSTextView else { return }
        text.setSelectedRange(NSRange(location: (text.string as NSString).length, length: 0))
    }

    /// Whether the caret is on the first line of its text, for 1, or on the last, for -1.
    private func caretIsAtEdge(_ way: Int) -> Bool {
        guard let text = firstResponder as? NSTextView else { return false }
        let caret = text.firstRect(forCharacterRange: text.selectedRange(), actualRange: nil)
        let edge = text.firstRect(forCharacterRange: NSRange(location: way > 0 ? 0 : (text.string as NSString).length, length: 0), actualRange: nil)
        return abs(caret.midY - edge.midY) < 4
    }

    /// The keys of the Edit menu, since a program with no menu bar has none.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let keys = event.modifierFlags.intersection([.command, .option, .control, .shift])
        let acts: [String: Selector] = [
            "x": #selector(NSText.cut(_:)), "c": #selector(NSText.copy(_:)), "v": #selector(NSText.paste(_:)),
            "a": #selector(NSText.selectAll(_:)), "z": Selector(("undo:"))
        ]
        guard let key = Self.letter(of: event) else { return super.performKeyEquivalent(with: event) }
        if keys == [.command, .shift], key == "z" { return NSApp.sendAction(Selector(("redo:")), to: nil, from: self) }
        guard keys == .command else { return super.performKeyEquivalent(with: event) }
        if key == "n" {
            page.add()
            return true
        }
        if let act = acts[key] { return NSApp.sendAction(act, to: nil, from: self) }
        return super.performKeyEquivalent(with: event)
    }

    /// The Latin letter of a key, whatever alphabet the person types in.
    private static func letter(of event: NSEvent) -> String? {
        [6: "z", 7: "x", 8: "c", 9: "v", 0: "a", 45: "n"][event.keyCode]
    }
}

/// The content of a sheet, which takes the click that brings its window in front.
final class SheetHost<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
