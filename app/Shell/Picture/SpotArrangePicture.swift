import AppKit
import OpenspotCore
import SwiftUI

@MainActor
enum SpotArrangePicture {
    static func run(path: String, scene: PanelScene) -> Never {
        SpotPicture.start(isLight: scene.isLight)
        let model = SpotsModel(host: SpotQuietHost.shared, runs: SpotRuns())
        var mac = SpotMac().mac
        mac.reads = SpotReads(frontApp: { nil })
        model.runs.api = CommandAPI(mac: mac, places: model.files, runs: model.runs)
        Task { @MainActor in
            await model.reload()
            model.panelWillShow()
            try? await Task.sleep(for: .milliseconds(300))
            await model.waitForShows()
            model.selected = -1
            model.arrange()
            await model.settingsBook.read()
            if let at = scene.at {
                let parts = at.split(separator: "/", maxSplits: 1).map(String.init)
                if let place = ManagePlace(rawValue: parts[0]) {
                    for _ in 0..<50 where model.manage.items(of: place).isEmpty { try? await Task.sleep(for: .milliseconds(100)) }
                    model.open(place: place)
                }
                if parts.count > 1 { model.pick(parts[1]) }
            }
            if let view = scene.view { model.show(layout: view) }
            if let grouping = scene.grouping { model.show(grouping: grouping) }
            if scene.showsStore { model.show(tab: .about) }
            if scene.hidesPane { model.showPane(false) }
            if scene.isSmallest { model.keepColumns(list: SpotTokens.manageContentMin) }
            let seed = URL(fileURLWithPath: path).lastPathComponent
            let wallpaper = SpotWallpaper.picture(seed: seed, size: SpotTokens.libraryWindowSize).flatMap { $0.softened(sigma: SpotTokens.settingsStageBlur) }
            let content = PagePicture.still(LibraryView(model: model, wallpaper: wallpaper).environment(\.spotIsShown, true))
            let window = SpotSheetWindow.make(library: model, remembers: false, content: content)
            if scene.isSmallest { window.setContentSize(SpotTokens.libraryWindowMinSize) }
            PagePicture.save(window, to: path, isLight: scene.isLight, flattensGlass: true)
            if let search = scene.search {
                try? await Task.sleep(for: .milliseconds(500))
                model.searchManage(search)
            }
            if let point = scene.menuAt {
                try? await Task.sleep(for: .milliseconds(500))
                let origin = model.manage.panelOrigin
                model.openRowMenu(at: CGPoint(x: point.x - origin.x, y: point.y - origin.y))
            }
        }
        NSApplication.shared.run()
        exit(0)
    }
}
