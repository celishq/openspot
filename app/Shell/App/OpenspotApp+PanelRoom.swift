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
            guard let self, model.arranging == .library else { return true }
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
        window.keepLibrary()
        panel?.orderFrontRegardless()
    }

    func fly(to pane: CGRect) {
        panel?.fly(to: pane)
    }

    func dock(at place: LibraryPlace) {
        guard let library else { return }
        panel?.dock(in: library, at: place)
    }

    func undock(toward pane: CGRect?) {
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
