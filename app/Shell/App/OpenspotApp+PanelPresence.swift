import AppKit
import OpenspotCore

extension OpenspotApp: PanelPresence {
    func dismiss() {
        panel?.hide()
        guard NSApp.isActive else { return }
        if mac.front.returnsToOwn, let window = NSApp.orderedWindows.first(where: { $0.isVisible && $0.canBecomeKey && !($0 is SpotsPanel) }) {
            window.makeKeyAndOrderFront(nil)
        } else {
            mac.front.previous?.activate()
        }
    }

    func show() {
        if !model.isShown || model.isWarming { showWindow() }
    }

    func stepAside(_ isAside: Bool) {
        panel?.stepAside(isAside)
    }

    func takeFocus() {
        panel?.makeKey()
    }
}
