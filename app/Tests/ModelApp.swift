import Foundation
@testable import OpenspotCore

struct ModelApp: RunningApp {
    let model: SpotsModel

    func act(_ act: CardAct, on id: String) async -> Bool { await model.act(act, on: id) }
    func configChanged(_ change: ConfigChange, to config: KeptConfig) async { await model.configChanged(change, to: config) }
    func spotsChanged() async { await model.spotsChanged() }
    func status() async -> (update: String?, calls: Int, isFirstLaunch: Bool) { (nil, 0, false) }
    func checkUpdate() async -> Bool { false }
    func slowMotion(_ isOn: Bool?) async -> Bool? { await model.slowMotion(isOn) }
    func installUpdate() async -> Bool { false }
    func quit() async {}
    func forget() async {}
    func apply(_ theme: Theme) async {}
    func open(_ page: FlowSheet) async -> Bool { await model.open(page) }
    func ask(_ id: String, from caller: String?, title: String?) async -> Bool { await model.present(FlowSheet(spot: id, title: title), from: caller) }
    func leave(_ id: String) async -> Bool { await model.leave(id) }
    func push(_ id: String, route: String?, title: String?, replace: Bool) async -> Bool { false }
    func pop(_ id: String, all: Bool) async -> Bool { await all ? model.pop(in: id, all: true) : model.pop(in: id) }
    func openSession(_ id: String) async -> Bool { await model.openSession(id) }
    func take(_ act: PanelAct) async -> Bool { await model.take(act) }
    func panelState() async -> PanelState { await model.panelState }
    func stepSession(by steps: Int) async -> Bool { await model.stepSession(by: steps) }
    func review(_ id: String) async -> Bool {
        if await model.review(spot: id) { return true }
        if await model.isOwnSpot(id) { return false }
        return await openStore(id, search: nil)
    }
    func choose(for id: String) async -> Bool { false }
    func arrange() async {}
    func gridSpots() async -> [ArrangedSpot] { await model.gridSpots() }
    func pin(_ id: String) async -> GridPin { await model.pin(id) }
    func putOnTop(_ id: String) async -> GridTop { await model.putOnTop(id) }
    func searchSources() async -> [SearchSource] { await model.searchSources }
    func changeSearch(_ change: SearchChange) async -> [SearchSource] {
        await model.changeSearch(change)
        return await model.searchSources
    }
    func reveal(_ id: String) async -> Bool { false }
    func playground(at place: PlaygroundPlace?) async -> Bool { true }
    func changeSetting(_ key: String, of spot: String) async -> Bool { false }
    func allows(_ reason: String) async -> Bool { false }
    func grant(_ id: String?, needs: [MacAccess]) async -> Bool { await model.grant(id, needs: needs) }
    func grant() async -> AccessGrant? { await model.grant }
    func endGrant() async { await model.endGrant() }
    func askGrant() async { await model.askGrant() }
    func openSettings(at place: SettingsPlace?) async { await model.openSettings(at: place) }
}
