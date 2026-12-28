import AppKit
import OpenspotCore

extension OpenspotApp: PanelPresence {
    func dismiss(returnsFocus: Bool) {
        panel?.hide()
        guard returnsFocus, NSApp.isActive else { return }
        if mac.front.returnsToOwn, let window = NSApp.orderedWindows.first(where: { $0.isVisible && $0.canBecomeKey && !($0 is SpotsPanel) }) {
            window.makeKeyAndOrderFront(nil)
        } else {
            mac.front.previous?.activate()
        }
    }

    func show() {
        if raiseOverHub() { return }
        if !model.isShown || model.isWarming { showWindow() }
    }

    func takeFocus() {
        panel?.makeKey()
    }
}
