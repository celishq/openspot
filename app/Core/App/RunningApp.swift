import Foundation

public protocol RunningApp: Sendable {
    func configChanged(_ change: ConfigChange, to config: KeptConfig) async
    func spotsChanged() async
    func offer(_ needed: [Spot], of spot: String) async
    func status() async -> (calls: Int, isFirstLaunch: Bool)
    var update: AppUpdate? { get async }
    func quit() async
    func end(with change: StateChange) async -> Bool
    func apply(_ theme: Theme) async
    func prepareSwitch() async -> [String: OpenWork]
    func wallpapers() async -> [Wallpaper]
    func take(_ change: SetupChange, theme: Theme) async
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
    func changeSearch(_ change: SearchChange) async throws -> [SearchSource]
    func aliases() async -> [AliasStanding]
    func add(alias word: String, to spot: String, run: String?) async throws -> AliasChange
    func remove(alias word: String) async throws -> Alias
    func openStore(_ id: String?, search: String?) async -> Bool
    func openStore(source text: String) async -> Bool
    func openStore(proposal event: String, title: String?, _ fetch: @escaping @Sendable () async throws -> StoreSource) async throws -> StoreSource?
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
    func channels() async -> [Channel]
    func addChannel(named name: String, server: String, keep: Int, for spot: Spot?) async throws -> String
    func removeChannel(_ id: String) async throws
    func answer(message id: String, version: String?, with text: String, among channels: Set<String>?, isQuiet: Bool) async throws
}

extension RunningApp {
    public func channels() async -> [Channel] {
        []
    }

    public func addChannel(named name: String, server: String, keep: Int, for spot: Spot?) async throws -> String {
        ""
    }

    public func removeChannel(_ id: String) async throws {}

    public func answer(message id: String, version: String?, with text: String, among channels: Set<String>?, isQuiet: Bool) async throws {}

    public func prepareSwitch() async -> [String: OpenWork] {
        [:]
    }

    public func wallpapers() async -> [Wallpaper] {
        []
    }

    public func take(_ change: SetupChange, theme: Theme) async {
        await spotsChanged()
        await apply(theme)
    }

    public func ask(_ id: String, from caller: String?, title: String?) async -> Bool {
        await open(FlowSheet(spot: id))
    }

    public func openTimeline(spot: String?) async {}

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

    public func openStore(proposal event: String, title: String?, _ fetch: @escaping @Sendable () async throws -> StoreSource) async throws -> StoreSource? {
        nil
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

    public func changeSearch(_ change: SearchChange) async throws -> [SearchSource] {
        []
    }

    public func aliases() async -> [AliasStanding] {
        []
    }

    public func add(alias word: String, to spot: String, run: String?) async throws -> AliasChange {
        throw SpotError.failed(1, "Openspot cannot keep an alias here.")
    }

    public func remove(alias word: String) async throws -> Alias {
        throw SpotError.failed(1, "Openspot has no alias `\(word)`.")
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
