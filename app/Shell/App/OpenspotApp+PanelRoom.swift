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

    func showLibrary(_ isShown: Bool) {
        guard isShown else {
            guard let window = library else { return }
            library = nil
            window.closed = {}
            window.orderOut(nil)
            DispatchQueue.main.async { [weak self] in
                window.close()
                self?.focusPanel()
            }
            return
        }
        let window = library ?? SpotSheetWindow.make(library: model, content: LibraryView(model: model))
        window.shouldClose = { [weak self] in
            guard let self, model.isLibraryOpen else { return true }
            model.endArranging()
            return false
        }
        window.closed = { [weak self] in
            guard let self else { return }
            model.endArranging()
            library = nil
        }
        library = window
        window.show()
        window.moved()
        if panel?.isVisible == true { panel?.orderFrontRegardless() }
    }

    func dock(at pane: DockFrame) {
        panel?.dock(at: pane)
    }

    func stow(_ isStowed: Bool) {
        if isStowed, let library {
            panel?.contentView?.alphaValue = 0
            library.contentView?.layoutSubtreeIfNeeded()
            library.displayIfNeeded()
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

    func focusLibrary() {
        library?.focus()
    }

    func resetPlace() {
        panel?.resetPlace()
    }
}
