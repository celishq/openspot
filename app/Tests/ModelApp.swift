import Foundation
@testable import OpenspotCore

struct ModelApp: RunningApp {
    nonisolated(unsafe) static var restarts = 0
    let model: SpotsModel

    func restart() async -> Bool {
        Self.restarts += 1
        return true
    }

    func act(_ act: CardAct, on id: String) async -> Bool { await model.act(act, on: id) }
    func configChanged(_ change: ConfigChange, to config: KeptConfig) async { await model.configChanged(change, to: config) }
    func spotsChanged() async { await model.spotsChanged() }
    func status() async -> (calls: Int, isFirstLaunch: Bool) { (0, false) }
    func slowMotion(_ isOn: Bool?) async -> Bool? { await model.slowMotion(isOn) }
    func quit() async {}
    func forget() async {}
    func wear(_ skin: Skin?) async { await model.wear(skin) }
    func openSkins(_ picture: URL?) async -> Bool { true }
    func apply(_ theme: Theme) async {}
    func open(_ page: FlowSheet) async -> Bool { await model.open(page) }
    func ask(_ id: String, from caller: String?, title: String?) async -> Bool { await model.present(FlowSheet(spot: id, title: title), from: caller) }
    func leave(_ id: String) async -> Bool { await model.leave(id) }
    func push(_ id: String, route: String?, title: String?, replace: Bool) async -> Bool { false }
    func pop(_ id: String, all: Bool) async -> Bool { await all ? model.pop(in: id, all: true) : model.pop(in: id) }
    func openSession(_ id: String) async -> Bool { await model.openSession(id) }
    func take(_ act: PanelAct) async -> Bool { await model.take(act) }
    func answer(to alert: PanelAlert) async -> AlertEnd { await model.alerts.wait(for: alert) }
    func removeAlert(_ key: PanelAlert.Key) async { await model.alerts.remove(key) }
    func panelState() async -> PanelState { await model.panelState }
    func stepSession(by steps: Int) async -> Bool { await model.stepSession(by: steps) }
    func review(_ id: String) async -> Bool {
        if await model.review(spot: id) { return true }
        if await model.isOwnSpot(id) { return false }
        return await openStore(id, search: nil)
    }
    func choose(for id: String) async -> Bool { false }
    func openStore(_ id: String?, search: String?) async -> Bool { await model.showStore(id, search: search) }
    func arrange(at tab: HubTab?) async {}
    func panelSpots() async -> [ArrangedSpot] { await model.panelSpots() }
    func top(_ id: String, selects: Bool) async -> PanelPlace { await model.top(id, selects: selects) }
    func takeOff(_ id: String) async -> Bool { await model.takeOff(id) }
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
    func nextGrantStep() async { await model.nextGrantStep() }
    func openSettings(at place: SettingsPlace?) async { await model.openSettings(at: place) }
}
