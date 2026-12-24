import AppKit
import OpenspotCore
import SwiftUI

final class SpotSheetWindow: NSWindow, NSWindowDelegate {
    private var isPresent = false
    private var startsFocused = true
    var takesEscape: () -> Bool = { false }
    var takesEvent: (NSEvent) -> Bool = { _ in false }
    var closed: () -> Void = {}
    var shouldClose: () -> Bool = { true }
    var moved: () -> Void = {}
    private var declared: CGSize?
    var book: SettingsBook?
    private var sidebar: CGFloat?
    private var tap = ModifierTap()
    var heldKey: NSEvent?

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        record(event) || super.performKeyEquivalent(with: event)
    }

    override func makeFirstResponder(_ responder: NSResponder?) -> Bool {
        guard super.makeFirstResponder(responder) else { return false }
        guard let key = heldKey, let editor = (responder as? NSSearchField)?.currentEditor() else { return true }
        heldKey = nil
        editor.moveToEndOfDocument(nil)
        editor.keyDown(with: key)
        return true
    }

    override func makeKeyAndOrderFront(_ sender: Any?) {
        let isOpening = !isVisible
        super.makeKeyAndOrderFront(sender)
        if isOpening, !startsFocused { makeFirstResponder(nil) }
    }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .flagsChanged { book?.keyboard.hold(event.pressedModifiers) }
        if record(event) || takesEvent(event) { return }
        if event.type == .keyDown, event.actionKey == ActionKey(name: "w", isCommand: true) { return performClose(nil) }
        if event.type == .keyDown, let key = event.actionKey, !key.isCommand, !textKeeps(key) {
            if key.name == "escape", !(firstResponder is NSText), book?.recording == nil { return takesEscape() ? () : performClose(nil) }
        }
        super.sendEvent(event)
    }

    private func record(_ event: NSEvent) -> Bool {
        guard let book, book.recording != nil else { return false }
        if event.type == .flagsChanged {
            guard let modifier = tap.take(event.keyModifiers, at: event.timestamp) else { return false }
            return book.recordTap(modifier)
        }
        guard event.type == .keyDown else { return false }
        tap.spoil()
        let modifiers = event.keyModifiers
        let name = Shortcut(code: UInt32(event.keyCode), modifiers: modifiers)?.name ?? event.actionKey?.name ?? ""
        return book.record(key: name, modifiers: Shortcut.Modifiers.all.filter { modifiers.contains($0) }.compactMap(\.word))
    }

    #if OPENSPOT_TOOLS
    static var showsQuietly = false
    #endif

    func show() {
        #if OPENSPOT_TOOLS
        if Self.showsQuietly { return showQuietly() }
        #endif
        if !isPresent {
            isPresent = true
            AppPresence.open()
            prepare()
        }
        NSApp.activate(ignoringOtherApps: true)
        makeKeyAndOrderFront(nil)
    }

    func prepare() {
        if let declared {
            setContentSize(declared)
            center()
        }
        contentView?.layoutSubtreeIfNeeded()
        guard let sidebar else { return }
        contentView?.firstSplitView?.setPosition(sidebar, ofDividerAt: 0)
    }

    #if OPENSPOT_TOOLS
    private func showQuietly() {
        isPresent = true
        if let declared { setContentSize(declared) }
        setFrameOrigin(SpotTokens.offScreen)
        ignoresMouseEvents = true
        contentView?.layoutSubtreeIfNeeded()
        orderFrontRegardless()
    }
    #endif

    func windowWillReturnUndoManager(_ window: NSWindow) -> UndoManager? {
        book?.undo
    }

    func windowDidBecomeKey(_ notification: Notification) {
        book?.refresh(.outside)
    }

    func windowDidResignKey(_ notification: Notification) {
        book?.keyboard.hold(PressedModifiers())
    }

    func windowDidResize(_ notification: Notification) {
        moved()
    }

    func windowDidMove(_ notification: Notification) {
        moved()
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        shouldClose()
    }

    func windowWillClose(_ notification: Notification) {
        guard isPresent else { return }
        isPresent = false
        AppPresence.close()
        book?.closed()
        closed()
    }

    static func make(pages title: String, name: String, size: CGSize, content: some View) -> SpotSheetWindow {
        let window = make(
            remembers: false, title: title, name: name, size: size, minSize: SpotTokens.pageWindowMinSize, bridges: true, content: content
        )
        window.declared = size
        window.sidebar = SpotTokens.pageSidebarIdeal
        return window
    }

    static func make(remembers: Bool = true, title: String, name: String, size: CGSize = SpotTokens.windowSize, minSize: CGSize = SpotTokens.windowMinSize, bridges: Bool = false, startsFocused: Bool = true, content: some View) -> SpotSheetWindow {
        let window = SpotSheetWindow(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = title
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.minSize = minSize
        window.delegate = window
        if remembers { window.setFrameAutosaveName(name) }
        let host = NSHostingController(rootView: content)
        host.sizingOptions = []
        if bridges {
            host.sceneBridgingOptions = .all
            window.isOpaque = true
            window.backgroundColor = .windowBackgroundColor
            window.isMovableByWindowBackground = false
            window.toolbarStyle = .unified
            let toolbar = NSToolbar()
            toolbar.displayMode = .iconOnly
            window.toolbar = toolbar
        }
        window.setContentSize(size)
        if window.frame.origin == .zero { window.center() }
        host.view.frame = window.contentRect(forFrameRect: window.frame)
        window.contentViewController = host
        window.startsFocused = startsFocused
        return window
    }
}

extension NSView {
    var firstSplitView: NSSplitView? {
        self as? NSSplitView ?? subviews.lazy.compactMap(\.firstSplitView).first
    }
}
