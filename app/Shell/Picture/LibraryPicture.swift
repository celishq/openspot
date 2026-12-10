import AppKit
import OpenspotCore
import SwiftUI

@MainActor
enum LibraryPicture {
    static func run(path: String, scene: PanelScene, settings: SettingsPlace? = nil, store: StoreScene? = nil) -> Never {
        SpotPicture.start(isLight: scene.isLight)
        let model = SpotsModel(host: SpotQuietHost.shared, runs: SpotRuns())
        var mac = SpotMac().mac
        mac.reads = SpotReads(frontApp: { nil })
        model.runs.api = CommandAPI(mac: mac, places: model.files, runs: model.runs)
        Task { @MainActor in
            await model.reload()
            model.panelWillShow()
            await model.waitForShows()
            model.selected = -1
            model.arrange()
            await model.settingsBook.read()
            if let settings { model.openSettings(at: settings) }
            if let store { await open(store, in: model) }
            if let tab = scene.tab {
                await until { !model.library.store.isEmpty }
                model.show(tab: tab)
            }
            if let at = scene.at {
                let ids = at == "none" ? [] : at.split(separator: ",").map(String.init)
                await until { ids.allSatisfy { id in model.library.items.contains { $0.id == id } } }
                if ids.count == 1 { model.pick(at) } else { model.choose(Set(ids)) }
                await until { ids.count != 1 || model.library.pickedItem?.spot == nil || model.libraryStore?.page?.id == at || model.libraryStore?.about?.id == at }
            }
            if let view = scene.view { model.show(layout: view) }
            if let grouping = scene.grouping { model.show(grouping: grouping) }
            for group in model.library.groups where scene.folded.contains(group.title) { model.fold(group.id) }
            if scene.hidesPane { model.showPane(false) }
            if scene.hidesList { model.showList(false) }
            if scene.isSmallest { model.keepColumns(list: SpotTokens.libraryContentMin) }
            model.zoomCanvas(scene.zoom ?? .fit)
            if scene.showsSigners, let at = scene.at { model.showSigners(of: at) }
            let content = PagePicture.still(LibraryView(model: model).environment(\.spotIsShown, true).overlay(alignment: .topLeading) { SpotSubmenuPicture(model: model) })
            let window = SpotSheetWindow.make(library: model, remembers: false, content: content)
            if scene.isSmallest, settings != nil {
                let size = CGSize(width: SpotTokens.libraryDetails, height: SpotTokens.libraryWindowMinSize.height)
                window.minSize = size
                window.setContentSize(size)
            } else if scene.isSmallest {
                window.setContentSize(SpotTokens.libraryWindowMinSize)
            }
            PagePicture.save(window, to: path, isLight: scene.isLight, flattensGlass: true)
            await until { model.library.bounds != nil }
            if let search = scene.search {
                model.searchLibrary(search)
            }
            if let point = scene.menuAt {
                let origin = model.library.panelOrigin
                model.openRowMenu(at: CGPoint(x: point.x - origin.x, y: point.y - origin.y))
            }
            if let point = scene.actionsAt {
                let origin = model.library.panelOrigin
                model.showPickedMenu(at: CGPoint(x: point.x - origin.x, y: point.y - origin.y))
                await until { model.isMenuGrown }
                if let index = model.menu?.shown.firstIndex(where: { !$0.children.isEmpty }) { model.point(at: .menuRow(index)) }
            }
            if let place = scene.place {
                model.previewPlace(place)
            }
            if let cell = scene.point {
                let rect = cell.rect
                model.point(at: .panel(CGPoint(x: rect.midX, y: rect.midY)))
            }
            if let id = scene.dragged, let point = scene.dragAt {
                drag(id, to: point, from: scene.dragFrom, in: model)
            }
        }
        NSApplication.shared.run()
        exit(0)
    }

    private static func open(_ scene: StoreScene, in model: SpotsModel) async {
        await until { !model.library.store.isEmpty }
        guard let store = model.libraryStore else { fail("The Store has no spots.") }
        if let place = scene.place {
            guard let chosen = store.placesInOrder.first(where: { name(of: $0) == place }) else {
                fail("The Store has no place \(place). Name My spots or a source, such as Openspot.")
            }
            store.choose(chosen)
        }
        let spot = scene.spot
        model.openStorePage(spot)
        await until { store.page?.id == spot }
        guard let page = store.page, page.id == spot else { fail("\(name(of: store.place)) has no spot \(spot).") }
        if let sample = scene.sample {
            guard let found = page.samples.all.first(where: { $0.isNamed(sample) }) else { fail("\(spot) has no sample \(sample).") }
            store.show(sample: found.id)
        }
    }

    private static func name(of place: StorePlace) -> String {
        place.source?.name ?? "My spots"
    }

    private static func fail(_ reason: String) -> Never {
        FileHandle.standardError.write(Data("\(reason)\n".utf8))
        exit(1)
    }

    private static func until(_ fact: () -> Bool) async {
        for _ in 0..<100 where !fact() { try? await Task.sleep(for: .milliseconds(50)) }
    }

    private static func drag(_ id: String, to point: CGPoint, from start: CGPoint?, in model: SpotsModel) {
        let onPanel = model.library.panelPoint(of: point)
        let from = start.map { model.library.panelPoint(of: $0) }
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
