import Foundation
@testable import OpenspotCore

actor FakeRunningApp: RunningApp {
    private(set) var changes = 0
    private(set) var spotChanges = 0
    nonisolated let feed = FakeUpdateFeed()
    private(set) var update: AppUpdate?

    init() {
        update = AppUpdate(feed: feed) { _ in }
    }

    private(set) var quits = 0
    private(set) var ends: [StateChange] = []
    private(set) var opened: [String] = []
    private(set) var grants: [String] = []
    private var running: AccessGrant?
    private var calls = 0
    private var isFirstLaunch = false
    private var slow: Bool?

    private(set) var changeList: [ConfigChange] = []

    func configChanged(_ change: ConfigChange, to config: KeptConfig) {
        changes += 1
        changeList.append(change)
    }

    func offerSlowMotion() {
        slow = false
    }

    func slowMotion(_ isOn: Bool?) -> Bool? {
        if let isOn, slow != nil { slow = isOn }
        return slow
    }

    func dropUpdate() {
        update = nil
    }

    func grant(_ id: String, needs: [MacAccess]) -> Bool {
        grants.append(([id] + needs.map(\.rawValue)).joined(separator: " "))
        running = AccessGrant(spot: id, steps: needs)
        return true
    }

    func grant() -> AccessGrant? {
        running
    }

    func endGrant() {
        running = nil
    }

    private var openWork: [String: OpenWork] = [:]

    func run(_ name: String, as id: String) {
        openWork[id] = OpenWork(name: name)
    }

    func prepareSwitch() -> [String: OpenWork] {
        openWork
    }

    func offer(_ needed: [Spot], of spot: String) {}

    func spotsChanged() {
        spotChanges += 1
    }

    func status() -> (calls: Int, isFirstLaunch: Bool) {
        (calls, isFirstLaunch)
    }

    func quit() {
        quits += 1
    }

    var forgets: Int {
        ends.filter { $0 == .forget }.count
    }

    var restores: [Backup] {
        ends.compactMap { end in
            guard case .restore(let backup) = end else { return nil }
            return backup
        }
    }

    func end(with change: StateChange) -> Bool {
        ends.append(change)
        return true
    }

    private(set) var themes: [Theme] = []
    private(set) var skins: [Skin?] = []

    func apply(_ theme: Theme) {
        themes.append(theme)
    }

    private(set) var looksWorn = 0

    func wear(_ look: Look) {
        looksWorn += 1
        themes.append(look.theme)
        skins.append(look.skin)
    }

    func openSettings(at place: SettingsPlace?) {
        opened.append((["settings"] + (place.map { ["at", $0.place] } ?? [])).joined(separator: " "))
    }

    func open(_ page: FlowSheet) -> Bool {
        opened.append((["open", page.spot] + (page.query.map { ["query", $0] } ?? [])).joined(separator: " "))
        return page.spot != "gone"
    }

    func push(_ id: String, route: String?, title: String?, replace: Bool) -> Bool {
        opened.append((["push", id, route, replace ? "replace" : nil, title].compactMap { $0 }).joined(separator: " "))
        return id != "gone"
    }

    func pop(_ id: String, all: Bool) -> Bool {
        opened.append((["pop", id, all ? "all" : nil].compactMap { $0 }).joined(separator: " "))
        return id != "gone"
    }

    func openSession(_ id: String) -> Bool {
        opened.append("session open \(id)")
        return id != "gone"
    }

    func stepSession(by steps: Int) -> Bool {
        opened.append("session step \(steps)")
        return steps != 0
    }

    func review(_ id: String) -> Bool {
        opened.append("review \(id)")
        return id != "gone"
    }

    func act(_ act: CardAct, on id: String) -> Bool {
        opened.append("\(act.rawValue) \(id)")
        return id != "gone"
    }

    func choose(for id: String) -> Bool {
        opened.append("choose \(id)")
        return id != "gone"
    }

    func arrange(at tab: HubTab?) {
        opened.append(tab.map { "grid at \($0.rawValue)" } ?? "grid")
    }

    func take(_ act: PanelAct) -> Bool {
        guard act == .resetPlace else { return false }
        opened.append("reset place")
        return true
    }

    func openStore(_ id: String?, search: String?) -> Bool {
        opened.append((["store"] + [id, search.map { "search \($0)" }].compactMap { $0 }).joined(separator: " "))
        return true
    }

    func openStore(source text: String) -> Bool {
        opened.append("store source \(text)")
        return true
    }

    func openStore(proposal: StoreProposal) -> Bool {
        opened.append("store proposal \(proposal.event) \(proposal.file.path)")
        return true
    }


    func top(_ id: String, selects: Bool) -> PanelPlace {
        opened.append(selects ? "top \(id) select" : "top \(id)")
        return .placed(off: [])
    }

    func takeOff(_ id: String) -> Bool {
        opened.append("off \(id)")
        return true
    }

    func reveal(_ id: String) -> Bool {
        opened.append("reveal \(id)")
        return id != "gone"
    }

    func editTheme(of spot: String?, picture: URL?) -> Bool {
        opened.append((["theme"] + [spot, picture?.lastPathComponent].compactMap { $0 }).joined(separator: " "))
        return spot != "gone"
    }

    func openTimeline(spot: String?) {
        opened.append(spot.map { "timeline \($0)" } ?? "timeline")
    }

    func playground(at place: PlaygroundPlace?) -> Bool {
        opened.append("playground \(place?.place ?? "")")
        return place?.name != "gone"
    }

    func changeSetting(_ key: String, of spot: String) -> Bool {
        opened.append("change \(spot) \(key)")
        return spot != "gone"
    }


    private(set) var asked: [String] = []
    private var allowsActs = true

    func allows(_ reason: String) -> Bool {
        asked.append(reason)
        return allowsActs
    }

    func set(allows: Bool) {
        allowsActs = allows
    }

    func find(update version: String) {
        update = AppUpdate(feed: feed, kept: FoundUpdate(version: version, build: "1")) { _ in }
    }

    func set(update version: String, calls: Int, isFirstLaunch: Bool = false) async {
        await update?.downloaded(FoundUpdate(version: version, build: "1")) { [feed] in feed.installs += 1 }
        self.calls = calls
        self.isFirstLaunch = isFirstLaunch
    }
}
