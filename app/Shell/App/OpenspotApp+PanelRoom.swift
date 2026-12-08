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
            panel?.land()
            if panel?.isVisible == true { panel?.makeKey() }
            return
        }
        let window = library ?? SpotSheetWindow.make(library: model, content: LibraryView(model: model))
        window.closed = { [weak self, unowned window] in
            guard let self else { return }
            library = nil
            if model.manage.isPaneShown { panel?.fly(to: window.libraryPanelFrame(at: model.manage.panelOrigin)) }
            model.endArranging()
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
        if let window = library {
            library = nil
            window.closed = {}
            if model.manage.isPaneShown { panel?.fly(to: window.libraryPanelFrame(at: model.manage.panelOrigin)) }
            window.close()
        }
        panel?.dock(false)
    }

    func focusLibrary() {
        library?.focus()
    }

    func resetPlace() {
        panel?.resetPlace()
    }
}
