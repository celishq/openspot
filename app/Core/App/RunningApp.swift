import Foundation

public protocol RunningApp: Sendable {
    func configChanged(_ change: ConfigChange, to config: KeptConfig) async
    func spotsChanged() async
    func status() async -> (calls: Int, isFirstLaunch: Bool)
    var update: AppUpdate? { get async }
    func quit() async
    func end(with change: StateChange) async -> Bool
    func apply(_ theme: Theme) async
    func open(_ page: FlowSheet) async -> Bool
    func ask(_ id: String, from caller: String?, title: String?) async -> Bool
    func leave(_ id: String) async -> Bool
    func push(_ id: String, route: String?, title: String?, replace: Bool) async -> Bool
    func pop(_ id: String, all: Bool) async -> Bool
    func openSession(_ id: String) async -> Bool
    func stepSession(by steps: Int) async -> Bool
    func review(_ id: String) async -> Bool
    func act(_ act: CardAct, on id: String) async -> Bool
    func choose(for id: String) async -> Bool
    func arrange(at tab: HubTab?) async
    func panelSpots() async -> [ArrangedSpot]
    func top(_ id: String, selects: Bool) async -> PanelPlace
    func takeOff(_ id: String) async -> Bool
    func searchSources() async -> [SearchSource]
    func changeSearch(_ change: SearchChange) async -> [SearchSource]
    func openStore(_ id: String?, search: String?) async -> Bool
    func openStore(source text: String) async -> Bool
    func openStore(proposal: StoreProposal) async -> Bool
    func reveal(_ id: String) async -> Bool
    func playground(at place: PlaygroundPlace?) async -> Bool
    func openTimeline(spot: String?) async
    func changeSetting(_ key: String, of spot: String) async -> Bool
    func allows(_ reason: String) async -> Bool
    func holdingFocus<Value: Sendable>(_ work: @escaping @MainActor @Sendable () async -> Value) async -> Value
    func slowMotion(_ isOn: Bool?) async -> Bool?
    func grant(_ id: String?, needs: [MacAccess]) async -> Bool
    func grant() async -> AccessGrant?
    func endGrant() async
    func nextGrantStep() async
    func restart() async -> Bool
    func openSettings(at place: SettingsPlace?) async
    func take(_ act: PanelAct) async -> Bool
    func panelState() async -> PanelState
    func answer(to alert: PanelAlert) async -> AlertEnd
    func removeAlert(_ key: PanelAlert.Key) async
    func alerts() async -> [PanelAlert]
    func answerAlert(_ id: PanelAlert.ID, pressing button: String, values: [String: String]) async throws
    func closeAlert(_ id: PanelAlert.ID) async throws
    func keepAlertSenders(_ hasSenders: Bool, of account: String) async
}

extension RunningApp {
    public func ask(_ id: String, from caller: String?, title: String?) async -> Bool {
        await open(FlowSheet(spot: id))
    }

    public func answer(to alert: PanelAlert) async -> AlertEnd {
        .stopped
    }

    public func removeAlert(_ key: PanelAlert.Key) async {}

    public func alerts() async -> [PanelAlert] {
        []
    }

    public func answerAlert(_ id: PanelAlert.ID, pressing button: String, values: [String: String]) async throws {
        throw SpotError.failed(1, "No alert has the id \(id.uuidString.lowercased()).")
    }

    public func closeAlert(_ id: PanelAlert.ID) async throws {
        throw SpotError.failed(1, "No alert has the id \(id.uuidString.lowercased()).")
    }

    public func openTimeline(spot: String?) async {}

    public func keepAlertSenders(_ hasSenders: Bool, of account: String) async {}

    public func leave(_ id: String) async -> Bool {
        await pop(id, all: false)
    }

    public func slowMotion(_ isOn: Bool?) async -> Bool? {
        nil
    }

    public var update: AppUpdate? {
        get async { nil }
    }

    public func openStore(_ id: String?, search: String?) async -> Bool {
        false
    }

    public func openStore(source text: String) async -> Bool {
        false
    }

    public func openStore(proposal: StoreProposal) async -> Bool {
        false
    }

    public func panelSpots() async -> [ArrangedSpot] {
        []
    }

    public func top(_ id: String, selects: Bool) async -> PanelPlace {
        .unknown
    }

    public func takeOff(_ id: String) async -> Bool {
        false
    }

    public func searchSources() async -> [SearchSource] {
        []
    }

    public func changeSearch(_ change: SearchChange) async -> [SearchSource] {
        []
    }

    public func grant(_ id: String?, needs: [MacAccess]) async -> Bool {
        false
    }

    public func grant() async -> AccessGrant? {
        nil
    }

    public func endGrant() async {}

    public func nextGrantStep() async {}

    public func restart() async -> Bool {
        false
    }

    public func end(with change: StateChange) async -> Bool {
        false
    }

    public func take(_ act: PanelAct) async -> Bool {
        false
    }

    public func panelState() async -> PanelState {
        PanelState()
    }

    public func openSettings(at place: SettingsPlace?) async {}

    public func holdingFocus<Value: Sendable>(_ work: @escaping @MainActor @Sendable () async -> Value) async -> Value {
        await work()
    }
}
