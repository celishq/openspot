import AppKit
import OpenspotCore

extension OpenspotApp: AppWindows {
    func float(_ entry: SpotsModel.Entry, followsDrag: Bool) {
        windows.float(entry, followsDrag: followsDrag)
    }

    func hang(_ entry: SpotsModel.Entry) {
        windows.float(entry, followsDrag: false, under: menuBar?.frame(of: entry.id))
    }

    func land(_ id: String) {
        windows.land(id)
    }

    func window(_ entry: SpotsModel.Entry) {
        if model.isShown { panel?.hide() }
        recordFront()
        windows.window(entry)
    }

    func focusWindow(_ id: String) {
        windows.focus(id)
    }

    func showSettings() {
        if model.isShown { panel?.hide() }
        recordFront()
        windows.openSettings()
    }

    func openStore(file: URL) {
        Task { _ = await StoreWindow.show(model: model, source: file.path) }
    }

    func alert(_ ask: AccessAlert) {
        windows.alert(ask)
    }
}
