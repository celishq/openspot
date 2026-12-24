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

    func showDesktop(_ cards: [DesktopCard]) {
        desktop.show(cards)
    }

    var wallpapers: [Wallpaper] {
        NSScreen.screens.compactMap(\.wallpaper)
    }

    func show(_ wallpapers: [Wallpaper]) -> Bool {
        wallpapers.map { wallpaper in NSScreen.screens.first { $0.desktop?.id == wallpaper.display }?.show(wallpaper) ?? true }.allSatisfy(\.self)
    }

    func openStore(file: URL) {
        Task { _ = await model.showStore(source: file.path) }
    }

    func openTimeline(spot: String?) {
        Task { await TimelineWindow.show(model: model, spot: spot) }
    }

    func alert(_ ask: AccessGrant) {
        windows.alert(ask)
    }

    func showAccessDrag(into access: MacAccess?) {
        windows.showAccessDrag(into: access)
    }
}
