import AppKit
import OpenspotCore

struct SpotRunningApp: RunningApp {
    private static let answerPause: TimeInterval = 0.2

    let model: SpotsModel
    let update: AppUpdate?

    func configChanged(_ change: ConfigChange, to config: KeptConfig) async {
        await model.configChanged(change, to: config)
    }

    func spotsChanged() async {
        await model.spotsChanged()
    }

    func status() async -> (update: String?, calls: Int, isFirstLaunch: Bool) {
        await MainActor.run { (update?.readyVersion, model.actCount, model.isFirstLaunch) }
    }

    func slowMotion(_ isOn: Bool?) async -> Bool? {
        await MainActor.run { model.slowMotion(isOn) }
    }

    func checkUpdate() async -> Bool {
        await MainActor.run {
            guard let update else { return false }
            update.check()
            return true
        }
    }

    func installUpdate() async -> Bool {
        await MainActor.run { update?.restart() ?? false }
    }

    func quit() async {
        await MainActor.run {
            DispatchQueue.main.asyncAfter(deadline: .now() + Self.answerPause) { NSApp.terminate(nil) }
        }
    }

    func end(with change: StateChange) async -> Bool {
        await MainActor.run {
            guard let app = NSApp.delegate as? OpenspotApp else { return false }
            model.changeAtQuit = change
            switch change {
            case .forget: DispatchQueue.main.asyncAfter(deadline: .now() + Self.answerPause) { NSApp.terminate(nil) }
            case .restore: app.restart(after: Self.answerPause)
            }
            return true
        }
    }

    func apply(_ theme: Theme) async {
        await MainActor.run {
            model.take(theme)
        }
    }

    func wear(_ skin: Skin?) async {
        await MainActor.run {
            model.wear(skin)
        }
    }

    func wear(spots: [String: Skin?]) async {
        await MainActor.run {
            model.wear(spots: spots)
        }
    }

    func wear(_ look: Look) async {
        await SpotSkinCoat.shared.gather(look.skin, spots: look.cards)
        await MainActor.run {
            model.take(look.theme)
            model.wear(look.skin)
            model.wear(spots: look.cards)
            SpotSkinCoat.shared.dropGathered()
        }
    }

    func editSkin(of spot: String) async -> Bool {
        await model.lookStudio.edit(spot: spot)
    }

    func openSkins(_ picture: URL?) async -> Bool {
        await model.lookStudio.open(picture: picture)
    }

    func open(_ page: FlowSheet) async -> Bool {
        await model.open(page)
    }

    func ask(_ id: String, from caller: String?, title: String?) async -> Bool {
        await model.present(FlowSheet(spot: id, title: title), from: caller)
    }

    func leave(_ id: String) async -> Bool {
        await model.leave(id)
    }

    func push(_ id: String, route: String?, title: String?, replace: Bool) async -> Bool {
        await model.present(FlowSheet(spot: id, route: route, title: title), replace: replace)
    }

    func pop(_ id: String, all: Bool) async -> Bool {
        await all ? model.pop(in: id, all: true) : model.pop(in: id)
    }

    func take(_ act: PanelAct) async -> Bool {
        await model.take(act)
    }

    func panelState() async -> PanelState {
        await model.panelState
    }

    func openSession(_ id: String) async -> Bool {
        await model.openSession(id)
    }

    func stepSession(by steps: Int) async -> Bool {
        await model.stepSession(by: steps)
    }

    func choose(for id: String) async -> Bool {
        await model.chooseFiles(for: id)
    }

    func act(_ act: CardAct, on id: String) async -> Bool {
        await model.act(act, on: id)
    }

    func review(_ id: String) async -> Bool {
        if await model.review(spot: id) { return true }
        if await model.isOwnSpot(id) { return false }
        return await openStore(id, search: nil)
    }

    func arrange(at tab: HubTab?) async {
        await model.reopenHub(at: tab)
    }

    func panelSpots() async -> [ArrangedSpot] {
        await model.panelSpots()
    }

    func top(_ id: String, selects: Bool) async -> PanelPlace {
        await model.top(id, selects: selects)
    }

    func takeOff(_ id: String) async -> Bool {
        await model.takeOff(id)
    }

    func searchSources() async -> [SearchSource] {
        await model.searchSources
    }

    func changeSearch(_ change: SearchChange) async -> [SearchSource] {
        await model.changeSearch(change)
        return await model.searchSources
    }

    func openStore(_ id: String?, search: String?) async -> Bool {
        await model.showStore(id, search: search)
    }

    func openStore(source text: String) async -> Bool {
        await model.showStore(source: text)
    }

    func openStore(proposal: StoreProposal) async -> Bool {
        await model.showStore(proposal: proposal)
    }

    func reveal(_ id: String) async -> Bool {
        await model.reveal(id)
    }

    func playground(at place: PlaygroundPlace?) async -> Bool {
        await PlaygroundWindow.show(model: model, at: place)
    }

    func changeSetting(_ key: String, of spot: String) async -> Bool {
        await model.changeSetting(key, of: spot)
    }

    func allows(_ reason: String) async -> Bool {
        await model.allows(reason)
    }

    func grant(_ id: String?, needs: [MacAccess]) async -> Bool {
        await model.grant(id, needs: needs)
    }

    func grant() async -> AccessGrant? {
        await model.grant
    }

    func endGrant() async {
        await model.endGrant()
    }

    func nextGrantStep() async {
        await model.nextGrantStep()
    }

    func openSettings(at place: SettingsPlace?) async {
        await model.openSettings(at: place)
    }

    func restart() async -> Bool {
        await MainActor.run {
            guard let app = NSApp.delegate as? OpenspotApp else { return false }
            app.restart(after: Self.answerPause)
            return true
        }
    }

    func holdingFocus<Value: Sendable>(_ work: @escaping @MainActor @Sendable () async -> Value) async -> Value {
        await model.holdingFocus { await work() }
    }

}
