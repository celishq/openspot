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
            if let tab = scene.tab {
                for _ in 0..<50 where model.manage.store.isEmpty { try? await Task.sleep(for: .milliseconds(100)) }
                model.show(tab: tab)
            }
            if let at = scene.at {
                let ids = at == "none" ? [] : at.split(separator: ",").map(String.init)
                for _ in 0..<50 where !ids.allSatisfy({ id in model.manage.items.contains { $0.id == id } }) { try? await Task.sleep(for: .milliseconds(100)) }
                if ids.count == 1 { model.pick(at) } else { model.choose(Set(ids)) }
                for _ in 0..<50 where ids.count == 1 && model.manage.pickedItem?.spot != nil && model.arrangeStore?.page?.id != at && model.arrangeStore?.about?.id != at { try? await Task.sleep(for: .milliseconds(100)) }
            }
            if let view = scene.view { model.show(layout: view) }
            if let grouping = scene.grouping { model.show(grouping: grouping) }
            for group in model.manage.groups where scene.folded.contains(group.title) { model.fold(group.id) }
            if scene.showsStore, !model.manage.isAboutOpen { model.toggleAbout() }
            if scene.hidesPane { model.showPane(false) }
            if scene.hidesList { model.showList(false) }
            if scene.isSmallest { model.keepColumns(list: SpotTokens.manageContentMin) }
            if scene.showsSigners, let at = scene.at { model.showSigners(of: at) }
            let content = PagePicture.still(LibraryView(model: model, drawsPanel: true).environment(\.spotIsShown, true).overlay(alignment: .topLeading) { SpotSubmenuPicture(model: model) })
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
            if let point = scene.actionsAt {
                try? await Task.sleep(for: .milliseconds(500))
                let origin = model.manage.panelOrigin
                model.showPickedMenu(at: CGPoint(x: point.x - origin.x, y: point.y - origin.y))
                try? await Task.sleep(for: .milliseconds(300))
                if let index = model.menu?.shown.firstIndex(where: { !$0.children.isEmpty }) { model.point(at: .menuRow(index)) }
            }
            if let place = scene.place {
                try? await Task.sleep(for: .milliseconds(500))
                model.previewPlace(place)
            }
            if let cell = scene.point {
                try? await Task.sleep(for: .milliseconds(500))
                let rect = SpotPlacement(index: 0, row: cell.row, column: cell.column, size: .small).rect
                model.point(at: .panel(CGPoint(x: rect.midX, y: rect.midY)))
            }
            if let id = scene.dragged, let point = scene.dragAt {
                try? await Task.sleep(for: .milliseconds(500))
                drag(id, to: point, from: scene.dragFrom, in: model)
            }
        }
        NSApplication.shared.run()
        exit(0)
    }

    private static func drag(_ id: String, to point: CGPoint, from start: CGPoint?, in model: SpotsModel) {
        let origin = model.manage.panelOrigin
        let onPanel = CGPoint(x: point.x - origin.x, y: point.y - origin.y)
        let from = start.map { CGPoint(x: $0.x - origin.x, y: $0.y - origin.y) }
        guard let index = model.visible.firstIndex(where: { $0.id == id }), model.placements.indices.contains(index) else {
            model.dragItem(id, to: onPanel, from: from)
            return model.dragItem(id, to: onPanel, from: from)
        }
        let home = model.placements[index].rect
        let panel = SpotTokens.panelOrigin()
        model.dragSpot(id, by: .zero)
        model.dragSpot(id, by: CGSize(width: onPanel.x - panel.x - home.midX, height: onPanel.y - panel.y - home.midY))
    }
}
