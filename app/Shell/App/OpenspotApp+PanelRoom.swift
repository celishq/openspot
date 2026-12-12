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

    func showHub(_ isShown: Bool) {
        guard isShown else {
            guard let window = hub else { return }
            hub = nil
            window.closed = {}
            window.orderOut(nil)
            DispatchQueue.main.async { [weak self] in
                window.close()
                self?.focusPanel()
            }
            return
        }
        let window = hub ?? SpotSheetWindow.make(hub: model, content: HubView(model: model))
        window.shouldClose = { [weak self] in
            guard let self, model.isHubOpen else { return true }
            model.endArranging()
            return false
        }
        window.closed = { [weak self] in
            guard let self else { return }
            model.endArranging()
            hub = nil
        }
        hub = window
        window.show()
        window.moved()
        if panel?.isVisible == true { panel?.orderFrontRegardless() }
    }

    func dock(at pane: DockFrame) {
        panel?.dock(at: pane)
    }

    func stow(_ isStowed: Bool) {
        if isStowed, let hub {
            panel?.contentView?.alphaValue = 0
            hub.contentView?.layoutSubtreeIfNeeded()
            hub.displayIfNeeded()
            CATransaction.flush()
        }
        panel?.stow(isStowed)
    }

    func fly(isOpen: Bool, landed: @escaping @MainActor () -> Void) {
        guard let panel else { return landed() }
        panel.fly(isOpen: isOpen, landed: landed)
    }

    func undock() {
        panel?.undock()
        if panel?.isVisible == true { panel?.makeKey() }
    }

    private func focusPanel() {
        guard model.isShown, let panel, panel.isVisible else { return }
        NSApp.activate()
        panel.makeKey()
    }

    func focusHub() {
        hub?.focus()
    }

    func resetPlace() {
        panel?.resetPlace()
    }
}
