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
        guard isOn else { return }
        let window = library ?? SpotSheetWindow.make(library: model)
        window.closed = { [weak self] in
            self?.library = nil
            self?.model.endArranging()
        }
        library = window
        panel?.dock(true)
        window.show()
    }

    func dock(_ isDocked: Bool) {
        guard !isDocked else { return }
        if let window = library {
            library = nil
            window.closed = {}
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
