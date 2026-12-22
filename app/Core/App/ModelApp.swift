import Foundation

public struct ModelApp: RunningApp {
    let model: SpotsModel
    public var update: AppUpdate? = nil

    public init(model: SpotsModel, update: AppUpdate? = nil) {
        self.model = model
        self.update = update
    }

    public func offer(_ needed: [Spot], of spot: String) async {
        await model.offer(needed, of: spot)
    }

    public func configChanged(_ change: ConfigChange, to config: KeptConfig) async {
        await model.configChanged(change, to: config)
    }

    public func spotsChanged() async {
        await model.spotsChanged()
    }

    public func status() async -> (calls: Int, isFirstLaunch: Bool) {
        await MainActor.run { (model.actCount, model.isFirstLaunch) }
    }

    public func slowMotion(_ isOn: Bool?) async -> Bool? {
        await MainActor.run { model.slowMotion(isOn) }
    }

    public func quit() async {
        await MainActor.run { model.host.quit() }
    }

    public func end(with change: StateChange) async -> Bool {
        await MainActor.run {
            model.changeAtQuit = change
            switch change {
            case .forget:
                model.host.quit()
                return true
            case .restore:
                return model.host.restart()
            }
        }
    }

    public func apply(_ theme: Theme) async {
        await MainActor.run {
            model.take(theme)
        }
    }

    public func prepareSwitch() async -> [String: OpenWork] {
        await model.prepareSwitch()
    }

    public func take(_ change: SetupChange, look: Look) async {
        await model.gather(look)
        await model.take(change, theme: look.theme)
        await model.wearGathered(look)
    }

    public func wear(_ look: Look) async {
        await model.gather(look)
        await MainActor.run {
            model.take(look.theme)
            model.wearGathered(look)
        }
    }

    public func editTheme(of spot: String?, picture: URL?) async -> Bool {
        guard await model.lookStudio.open(picture: picture) else { return false }
        guard let spot else { return true }
        return await model.lookStudio.edit(spot: spot)
    }

    public func open(_ page: FlowSheet) async -> Bool {
        await model.open(page)
    }

    public func ask(_ id: String, from caller: String?, title: String?) async -> Bool {
        await model.present(FlowSheet(spot: id, title: title), from: caller)
    }

    public func leave(_ id: String) async -> Bool {
        await model.leave(id)
    }

    public func push(_ id: String, route: String?, title: String?, replace: Bool) async -> Bool {
        await model.present(FlowSheet(spot: id, route: route, title: title), replace: replace)
    }

    public func pop(_ id: String, all: Bool) async -> Bool {
        await all ? model.pop(in: id, all: true) : model.pop(in: id)
    }

    public func take(_ act: PanelAct) async -> Bool {
        await model.take(act)
    }

    public func panelState() async -> PanelState {
        await model.panelState
    }

    public func openSession(_ id: String) async -> Bool {
        await model.openSession(id)
    }

    public func stepSession(by steps: Int) async -> Bool {
        await model.stepSession(by: steps)
    }

    public func choose(for id: String) async -> Bool {
        await model.chooseFiles(for: id)
    }

    public func act(_ act: CardAct, on id: String) async -> Bool {
        await model.act(act, on: id)
    }

    public func review(_ id: String) async -> Bool {
        if await model.review(spot: id) { return true }
        if await model.isOwnSpot(id) { return false }
        return await openStore(id, search: nil)
    }

    public func arrange(at tab: HubTab?) async {
        await model.reopenHub(at: tab)
    }

    public func panelSpots() async -> [ArrangedSpot] {
        await model.panelSpots()
    }

    public func top(_ id: String, selects: Bool) async -> PanelPlace {
        await model.top(id, selects: selects)
    }

    public func takeOff(_ id: String) async -> Bool {
        await model.takeOff(id)
    }

    public func searchSources() async -> [SearchSource] {
        await model.searchSources
    }

    public func changeSearch(_ change: SearchChange) async throws -> [SearchSource] {
        try await model.saveChange(change)
        return await model.searchSources
    }

    public func aliases() async -> [AliasStanding] {
        await model.aliasStandings
    }

    public func add(alias word: String, to spot: String, run: String?) async throws -> AliasChange {
        try await model.add(alias: word, to: spot, run: run)
    }

    public func remove(alias word: String) async throws -> Alias {
        try await model.remove(alias: word)
    }

    public func openStore(_ id: String?, search: String?) async -> Bool {
        await model.showStore(id, search: search)
    }

    public func openStore(source text: String) async -> Bool {
        await model.showStore(source: text)
    }

    public func openStore(proposal: StoreProposal) async -> Bool {
        await model.showStore(proposal: proposal)
    }

    public func reveal(_ id: String) async -> Bool {
        await model.reveal(id)
    }

    public func playground(at place: PlaygroundPlace?) async -> Bool {
        await model.showPlayground(at: place)
    }

    public func changeSetting(_ key: String, of spot: String) async -> Bool {
        await model.changeSetting(key, of: spot)
    }

    public func openTimeline(spot: String?) async {
        await model.showTimeline(about: spot)
    }

    public func allows(_ reason: String) async -> Bool {
        await model.allows(reason)
    }

    public func grant(_ id: String?, needs: [MacAccess]) async -> Bool {
        await model.grant(id, needs: needs)
    }

    public func grant() async -> AccessGrant? {
        await model.grant
    }

    public func endGrant() async {
        await model.endGrant()
    }

    public func nextGrantStep() async {
        await model.nextGrantStep()
    }

    public func openSettings(at place: SettingsPlace?) async {
        await model.openSettings(at: place)
    }

    public func restart() async -> Bool {
        await MainActor.run { model.host.restart() }
    }

    public func holdingFocus<Value: Sendable>(_ work: @escaping @MainActor @Sendable () async -> Value) async -> Value {
        await model.holdingFocus { await work() }
    }
}
