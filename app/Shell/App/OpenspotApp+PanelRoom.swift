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
            panel?.dock(true)
            panel?.land()
            return
        }
        if let window = library, model.manage.isPaneShown { panel?.fly(to: window.libraryPanelFrame(at: model.manage.panelOrigin)) }
        panel?.dock(false)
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
