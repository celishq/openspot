import AppKit
import SwiftUI

/// The window of one sheet. It lies on the desktop, over the icons and under every window, and comes in front only while
/// the person writes in it.
final class SheetWindow: NSPanel {
    static let desktop = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)

    let state: SheetState
    /// Whether it lies where it belongs, so that its moves are the person's.
    var isPlaced = false
    private var height: CGFloat = 0
    private lazy var pull = SheetPull(of: self)

    init(state: SheetState) {
        self.state = state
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
        let host = SheetHost(rootView: SheetView(state: state, sized: { [weak self] in self?.fit($0) }))
        host.sizingOptions = []
        contentView = host
        dress()
        fit(NSHostingView(rootView: SheetView(state: state).fixedSize()).fittingSize)
    }

    /// Whether the person asked to write in it. The Mac else gives the keys to a sheet when the process starts.
    private var takesKeys = false
    override var canBecomeKey: Bool { takesKeys }

    /// The Mac selects all the words of a field that takes the caret, so the next letter would write over them. A click
    /// puts the caret where it lands afterwards.
    @discardableResult
    override func makeFirstResponder(_ responder: NSResponder?) -> Bool {
        let isTaken = super.makeFirstResponder(responder)
        if let text = firstResponder as? NSTextView { text.setSelectedRange(NSRange(location: (text.string as NSString).length, length: 0)) }
        return isTaken
    }

    /// Comes in front and takes the keys.
    func write() {
        takesKeys = true
        makeKeyAndOrderFront(nil)
    }

    /// The paper itself, without the room for its shadow.
    var paper: CGRect { Self.paper(of: frame) }
    private static func paper(of frame: CGRect) -> CGRect { frame.insetBy(dx: SheetView.margin, dy: SheetView.margin) }

    func put(at corner: CGPoint) {
        setFrameTopLeftPoint(CGPoint(x: corner.x - SheetView.margin, y: corner.y + SheetView.margin))
    }

    /// The Mac would keep the room for the shadow under the menu bar too, and so the paper off the top edge.
    override func constrainFrameRect(_ frame: NSRect, to screen: NSScreen?) -> NSRect { frame }

    var corner: CGPoint { CGPoint(x: paper.minX, y: paper.maxY) }

    /// Keeps where it lies now as its place.
    func keepPlace() { state.move(to: corner) }

    /// Whether it wears a new look, whose size it takes at once.
    private var isDressing = false

    /// Paper keeps its dark ink when the Mac is dark.
    func dress() {
        appearance = state.style(dark: false).isPaper ? NSAppearance(named: .aqua) : nil
        isDressing = isVisible
    }

    /// Takes the size of its content and keeps its top. It grows at once and shrinks after the paper has.
    private func fit(_ size: CGSize) {
        height = size.height
        guard size.height <= frame.height, size.width <= frame.width, isVisible, !isDressing else {
            isDressing = false
            return resize(to: size)
        }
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

    private func held(_ next: CGRect) -> CGRect {
        guard isPlaced, let room = screen?.visibleFrame else { return next }
        return Spread.grown(Self.paper(of: next), from: paper, in: room).insetBy(dx: -SheetView.margin, dy: -SheetView.margin)
    }

    override func becomeKey() {
        super.becomeKey()
        level = .floating
    }

    override func resignKey() {
        super.resignKey()
        takesKeys = false
        state.caret.focus = nil
        state.tidy()
        state.tell(.left)
    }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, takes(event) { return }
        if !pull.takes(event) { super.sendEvent(event) }
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        edits(event) || super.performKeyEquivalent(with: event)
    }

    /// Hands an event to what lies under it, past the pull.
    func pass(_ event: NSEvent) { super.sendEvent(event) }
}

/// The content of a sheet, which takes the click that brings its window in front.
final class SheetHost<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
