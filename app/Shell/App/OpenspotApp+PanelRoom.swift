import AppKit
import OpenspotCore

extension OpenspotApp: PanelRoom {
    func layOut(_ layout: Theme.Layout) {
        SpotLoadedTheme.shared.lay(layout)
        panel?.layOut()
    }

    func widen() {
        SpotLoadedTheme.shared.widen()
        panel?.layOut()
    }

    func bringFront(_ front: FrontSurface) {
        guard front == .hub else { return panel?.standAside(false) ?? () }
        let window = hub ?? SpotSheetWindow.make(hub: model, content: HubView(model: model))
        window.shouldClose = { [weak self] in
            guard let self, model.isHubOpen else { return true }
            model.closeHub()
            return false
        }
        window.closed = { [weak self] in
            guard let self else { return }
            model.closeHub()
            hub = nil
        }
        hub = window
        window.show()
        window.moved()
        panel?.contentView?.alphaValue = 0
        window.contentView?.layoutSubtreeIfNeeded()
        window.displayIfNeeded()
        CATransaction.flush()
        panel?.standAside(true)
    }

    func closeHubWindow() {
        guard let window = hub else { return }
        hub = nil
        window.closed = {}
        window.orderOut(nil)
        DispatchQueue.main.async { [weak self] in
            window.close()
            self?.focusPanel()
        }
    }

    private func focusPanel() {
        guard model.isShown, let panel, panel.isVisible else { return }
        NSApp.activate()
        panel.makeKey()
    }

    func resetPlace() {
        panel?.resetPlace()
    }
}
