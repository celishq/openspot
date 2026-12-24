import AppKit
import OpenspotCore
import SwiftUI

class AppWindow: NSWindow, NSWindowDelegate {
    private var isPresent = false
    private var declared: CGSize?
    private var sidebar: CGFloat?
    var closed: () -> Void = {}

    var closesOnEscape: Bool {
        true
    }

    init(title: String, name: String, size: CGSize, minSize: CGSize, remembers: Bool = true, content: some View) {
        super.init(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        self.title = title
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        isReleasedWhenClosed = false
        self.minSize = minSize
        delegate = self
        if remembers { setFrameAutosaveName(name) }
        let host = NSHostingController(rootView: content)
        host.sizingOptions = []
        host.sceneBridgingOptions = .all
        toolbarStyle = .unified
        let toolbar = NSToolbar()
        toolbar.displayMode = .iconOnly
        self.toolbar = toolbar
        setContentSize(size)
        if frame.origin == .zero { center() }
        host.view.frame = contentRect(forFrameRect: frame)
        contentViewController = host
    }

    convenience init(pages title: String, name: String, size: CGSize, content: some View) {
        self.init(title: title, name: name, size: size, minSize: SpotTokens.pageWindowMinSize, remembers: false, content: content)
        declared = size
        sidebar = SpotTokens.pageSidebarIdeal
    }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, event.actionKey == ActionKey(name: "w", isCommand: true) { return performClose(nil) }
        if closesOnEscape, isEscape(event) { return performClose(nil) }
        super.sendEvent(event)
    }

    func isEscape(_ event: NSEvent) -> Bool {
        guard event.type == .keyDown, let key = event.actionKey, !key.isCommand, !textKeeps(key) else { return false }
        return key.name == "escape" && !(firstResponder is NSText)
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

    func windowWillClose(_ notification: Notification) {
        guard isPresent else { return }
        isPresent = false
        AppPresence.close()
        endContent()
        closed()
    }

    func endContent() {}
}

extension NSView {
    var firstSplitView: NSSplitView? {
        self as? NSSplitView ?? subviews.lazy.compactMap(\.firstSplitView).first
    }
}
