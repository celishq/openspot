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

    func arrange(_ isOn: Bool) {
        guard isOn else {
            guard let window = library else { return }
            library = nil
            window.closed = {}
            window.close()
            return
        }
        let window = library ?? SpotSheetWindow.make(library: model, content: LibraryView(model: model))
        window.shouldClose = { [weak self] in
            guard let self, model.arranging == .full else { return true }
            model.endArranging()
            return false
        }
        window.closed = { [weak self] in
            guard let self else { return }
            model.endArranging()
            library = nil
        }
        library = window
        if model.manage.isPaneShown { panel?.fly(to: window.libraryPanelFrame(at: model.manage.columns.panelOrigin(in: window.contentLayoutRect.width, top: window.frame.height - window.contentLayoutRect.maxY))) }
        window.show()
        panel?.orderFrontRegardless()
    }

    func dock(_ isDocked: Bool) {
        guard !isDocked else {
            guard let window = library, let panel else { return }
            window.resized = { [weak self, weak window] in
                guard let self, let window else { return }
                self.panel?.follow(window, at: self.model.manage.panelOrigin)
            }
            panel.dock(in: window)
            return
        }
        library?.resized = {}
        let pane = library.flatMap { model.manage.isPaneShown ? $0.libraryPanelFrame(at: model.manage.panelOrigin) : nil }
        panel?.undock(toward: pane)
    }

    func land() {
        panel?.land()
        if panel?.isVisible == true { panel?.makeKey() }
    }

    func focusLibrary() {
        library?.focus()
    }

    func resetPlace() {
        panel?.resetPlace()
    }
}
