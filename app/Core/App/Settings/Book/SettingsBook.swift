import Foundation
import Observation

@MainActor
@Observable
public final class SettingsBook {
    public private(set) var access = AccessFacts()
    public private(set) var spots = SpotStandings()
    public private(set) var rows = SettingRows()
    @ObservationIgnored private(set) var pictures: [String: URL] = [:]
    public private(set) var looks: [ListedTheme] = []
    public private(set) var agents: [Agent] = []
    public private(set) var account: AccountStatus?
    public internal(set) var settingItems: [String: SettingItems] = [:]
    private(set) var listDefaults: [String: [SettingsListEntry]] = [:]
    public internal(set) var author: Author?
    private var settledAuthor: String?

    public var isAuthorSettled: Bool {
        author.map { $0.account == settledAuthor } ?? false
    }
    public private(set) var index = SettingsIndex()
    public var target: String? {
        model?.hub.page.mark
    }
    public private(set) var keyboardPage = KeyboardPage()
    public private(set) var recording: String?
    public internal(set) var note: SettingsNote?
    public internal(set) var shown: [String: String] = [:]
    private var clashCounts: [String: Int] = [:]
    var pending: [String: String] = [:] {
        didSet { if pending != oldValue { settleKeyboardPage() } }
    }
    public private(set) var isOpen = false
    @ObservationIgnored public let keyboard = KeyboardFocus(clock: RunClock())
    @ObservationIgnored weak var model: SpotsModel?
    @ObservationIgnored public let chop = OwnChop()
    @ObservationIgnored public let undo = UndoManager()
    @ObservationIgnored public internal(set) var searchRows = ItemList()
    @ObservationIgnored var rowsRead: Task<Void, Never>?
    @ObservationIgnored private var landing: SettingsPlace?
    @ObservationIgnored private var reading: Task<Void, Never>?
    @ObservationIgnored private var readID = 0
    @ObservationIgnored private(set) var building: Task<Void, Never>?
    @ObservationIgnored private(set) var builds = 0
    @ObservationIgnored private var isAhead = false
    @ObservationIgnored private var sample: Ring?

    public init() {
        chop.book = self
    }

    private func takePictures() {
        let shown = rows.all.compactMap { row in row.picture(of: value(of: row).text).map { (row.spot, $0) } }
        let next = Dictionary(shown) { first, _ in first }
        guard next != pictures else { return }
        pictures = next
        model?.takeHubItems()
    }

    public func value(of row: SettingRow) -> SettingValue {
        if pending[row.item] == nil, row.spot == ReservedSetting.appSpot, row.value == SettingRow.unreadValue { return .unread }
        let text = pending[row.item] ?? row.value
        return SettingValue(text.flatMap { $0.isEmpty && (row.kind != .files || row.default == nil) ? nil : $0 } ?? row.default ?? "", of: row.kind)
    }

    func open(at place: SettingsPlace?, reads: Bool = true) {
        let opens = !isOpen
        isOpen = true
        if let place { landing = lacks(place) ? place : nil }
        if reads && place != nil || opens && !isAhead || landing != nil && !isReading { refresh() }
    }

    func readAhead() {
        guard !isOpen, !isAhead, reading == nil, let api = model?.runs.api else { return }
        isAhead = true
        build()
        startReading(api.system.reads(.all, in: api))
    }

    public func closed() {
        isOpen = false
        if !shown.isEmpty { shown = [:] }
        recording = nil
        keyboard.end()
        landing = nil
        if reading != nil || building != nil { isAhead = false }
        reading?.cancel()
        reading = nil
        building?.cancel()
        building = nil
    }

    public func refresh(_ scope: SystemFacts.Scope = .all) {
        if !isOpen { isAhead = false }
        guard isOpen, scope == .all || !isReading, let api = model?.runs.api else { return }
        build()
        startReading(api.system.reads(scope, in: api))
    }

    func rebuild() {
        guard isOpen else {
            isAhead = false
            return
        }
        build()
    }

    var isReading: Bool {
        reading != nil
    }

    public func read() async {
        guard let api = model?.runs.api else { return }
        isOpen = true
        startReading(api.system.reads(.all, in: api))
        await reading?.value
        await building?.value
        guard !pending.isEmpty else { return }
        pending = [:]
        takePictures()
    }

    private func startReading(_ reads: [@Sendable () async -> SystemFact]) {
        reading?.cancel()
        readID += 1
        let id = readID
        reading = Task { [weak self] in
            await self?.readFacts(reads)
            guard let self, self.readID == id else { return }
            self.reading = nil
        }
    }

    private func readFacts(_ reads: [@Sendable () async -> SystemFact]) async {
        await withTaskGroup(of: SystemFact.self) { group in
            for read in reads { group.addTask(operation: read) }
            for await _ in group {
                guard !Task.isCancelled else { return }
                build()
            }
        }
    }

    private func build() {
        guard let model, let api = model.runs.api else { return }
        let basis = model.settingsBasis
        building?.cancel()
        building = Task { [weak self] in
            let built = await Self.facts(basis, api: api)
            guard let self, !Task.isCancelled else { return }
            builds += 1
            take(built.facts, index: built.index)
            if let account = built.facts.account, let id = account.id {
                let places = model.files
                let edition = chop.edition
                let read = await Task.detached(priority: .userInitiated) { places.readAuthor(account: id, handle: account.handle) }.value
                guard !Task.isCancelled else { return }
                take(read, since: edition)
                if read.isConfirmed || read.handle == nil, settledAuthor != id { settledAuthor = id }
                Task { [weak self] in
                    await Task.detached(priority: .utility) { await places.refreshHandle(of: id, handle: account.handle) }.value
                    guard let edition = self?.chop.edition else { return }
                    let checked = await Task.detached(priority: .utility) { places.readAuthor(account: id, handle: account.handle) }.value
                    guard let self else { return }
                    take(checked, since: edition)
                    if settledAuthor != id { settledAuthor = id }
                }
            }
            if let place = landing {
                landing = nil
                model.showSettings(at: place)
            }
        }
    }

    @concurrent
    private nonisolated static func facts(_ basis: SettingsBasis, api: CommandAPI) async -> (facts: SettingsFacts, index: SettingsIndex) {
        let facts = SettingsFacts(basis, system: api.system.facts, in: api)
        return (facts, SettingsIndex(rows: facts.rows))
    }

    private func lacks(_ place: SettingsPlace) -> Bool {
        switch place {
        case .row(let item), .adding(let item): rows.row(item) == nil
        case .page(.spotOf(let id)): spots.standing(id) == nil
        case .search, .page: false
        }
    }

    private func take(_ read: Author, since edition: Int) {
        var next = read
        if let author, author.account == read.account, !chop.isSettled(since: edition) { next = read.with(author.chop, isConfirmed: read.isConfirmed) }
        if next != author { author = next }
    }

    private func take(_ next: SettingsFacts, index nextIndex: SettingsIndex) {
        let isIndexed = next.access == access && next.spots == spots && next.rows == rows
        if next.access != access { access = next.access }
        if next.spots != spots {
            spots = next.spots
            model?.takeHubItems()
        }
        if next.rows != rows {
            rows = next.rows
            takePictures()
        }
        hideChangedSecrets()
        if next.looks != looks { looks = next.looks }
        if next.agents != agents { agents = next.agents }
        if next.account != account {
            account = next.account
            model?.storeWatch?.wake()
        }
        if next.listDefaults != listDefaults { listDefaults = next.listDefaults }
        if !isIndexed {
            index = nextIndex
            settleKeyboardPage()
        }
        take(search: rows)
    }

    func turn(from last: HubPage, to next: HubPage) {
        if !next.isSame(as: last) {
            recording = nil
            keyboard.end()
        }
        if next.mark != last.mark { settleKeyboardPage() }
    }

    private func settleKeyboardPage() {
        let next = KeyboardPage(rows: rows, spots: spots, target: target, isSet: { value(of: $0) != .unset })
        if next != keyboardPage { keyboardPage = next }
    }

    public func point(at row: SettingRow) {
        model?.hub.mark(setting: row.item)
        settleKeyboardPage()
    }

    public func startRecording(_ row: SettingRow) {
        recording = row.item
    }

    @discardableResult
    public func record(key name: String, modifiers: [String]) -> Bool {
        guard let id = recording, let row = rows.row(id) else { return false }
        if name == "escape" {
            recording = nil
            return true
        }
        if name == "backspace", modifiers.isEmpty {
            recording = nil
            Task { await remove(row) }
            return true
        }
        let value = (modifiers + [name]).joined(separator: "+")
        if let refusal = row.isPanelShortcut ? KeyMeaning.refusal(of: value, for: row.name) : Self.refusal(of: value, modifiers) {
            note = SettingsNote(words: refusal)
            return true
        }
        recording = nil
        Task { await set(row, to: value) }
        return true
    }

    private static func refusal(of value: String, _ modifiers: [String]) -> String? {
        guard modifiers.contains(where: { ["cmd", "ctrl", "option"].contains($0) }) else { return "Add ⌥ or ⌃ to the key" }
        guard let shortcut = Shortcut(text: value), shortcut.isAppKey else { return nil }
        return "\(shortcut.label) \(Shortcut.appUse). Add ⌥, ⌃ or ⇧ to it"
    }

    @discardableResult
    public func recordTap(_ modifier: Shortcut.Modifiers) -> Bool {
        guard let word = modifier.word else { return false }
        return recordSpotKey(word)
    }

    @discardableResult
    public func recordShake() -> Bool {
        recordSpotKey(Trigger.shake.text)
    }

    private func recordSpotKey(_ value: String) -> Bool {
        guard let id = recording, let row = rows.row(id), row.isSpotKey else { return false }
        recording = nil
        Task { await set(row, to: value) }
        return true
    }

    public func set(_ row: SettingRow, to value: String) async {
        remember([row], named: row.title)
        await write(row, to: value)
        if row.kind == .key, rows.clash(of: row.item) != nil { clashCounts[row.item, default: 0] += 1 }
    }

    public func clashes(of item: String) -> Int {
        clashCounts[item] ?? 0
    }

    func write(_ row: SettingRow, to value: String) async {
        pending[row.item] = value
        if row.pictures != nil { takePictures() }
        await run(SettingCall.setting(row.spot, row.key, to: value.isEmpty ? nil : value), as: "setting set")
    }

    public func playSample(of sound: Sound) {
        sample?.stop()
        sample = sound == .silence ? nil : model?.toasts.ring(Chime(sound: sound))
    }

    public func chosen(_ row: SettingRow) -> String {
        pending[row.item] ?? row.value ?? ""
    }

    public func choose(_ value: String, for row: SettingRow) async {
        if value.isEmpty { await remove(row) } else { await set(row, to: value) }
    }

    public func set(_ row: SettingRow, on isOn: Bool) async {
        await set(row, to: String(isOn))
    }

    public func items(of row: SettingRow) -> [String] {
        value(of: row).items
    }

    public func entries(of row: SettingRow) -> [SettingsListEntry] {
        let defaults = row.isOfApp ? listDefaults[row.key] ?? [] : []
        let own = row.kind == .list ? items(of: row) : [value(of: row).text].filter { !$0.isEmpty }
        return (row.kind == .list || own.isEmpty ? defaults : []) + own.map { SettingsListEntry(text: $0, isDefault: false) }
    }

    public func add(_ item: String, to row: SettingRow) async {
        let items = items(of: row)
        guard !item.isEmpty, !item.contains("\n"), !items.contains(item) else { return }
        await set(row, to: (items + [item]).joined(separator: "\n"))
    }

    public func remove(_ item: String, from row: SettingRow) async {
        let items = items(of: row).filter { $0 != item }
        guard items.isEmpty, row.default != nil else { return await set(row, to: items.joined(separator: "\n")) }
        pending[row.item] = ""
        await run(SettingCall.setting(row.spot, row.key, to: ""), as: "setting set")
    }

    public func remove(_ row: SettingRow) async {
        remember([row], named: row.title)
        await erase(row)
    }

    func erase(_ row: SettingRow) async {
        pending[row.item] = ""
        if row.pictures != nil { takePictures() }
        await run(SettingCall.removing(row.spot, row.key), as: "setting remove")
    }

    public func use(theme name: String) async {
        rememberTheme()
        await run(ThemeCall.use(name), as: "theme use")
    }

    public func duplicate(theme name: String) async {
        await run(ThemeCall.duplicate(name), as: "theme duplicate")
    }

    public func delete(theme name: String) async {
        await run(ThemeCall.delete(name), as: "theme delete", says: true)
    }

    public func themePrompt(words: String) async -> String? {
        guard let api = model?.runs.api, let used = looks.first(where: \.isUsed) else { return nil }
        let answer = await api.answer(PromptCall.theme(used.name, words: words), as: "prompt theme")
        guard answer.code == 0 else {
            say(answer.errors)
            return nil
        }
        return answer.output
    }

    public func fix(_ standing: SpotStanding) async {
        guard standing.fix != nil else { return }
        if standing.readiness == .review, let use = standing.lock.refused.first {
            await allow(standing.id, use: use)
        } else {
            await allow(standing.id)
        }
    }

    func allow(_ spot: String) async {
        await run(AccessCall.grant(spot, end: false), as: "access grant")
    }

    func allow(_ spot: String, use: SpotUse) async {
        await run(SpotCall.allow(spot, use: use.rawValue), as: "spot allow")
    }

    public func allow(access: MacAccess) async {
        await run(AccessCall.grant(access.rawValue, end: false), as: "access grant")
    }

    public func say(_ words: String) {
        model?.toast(ToastNote(words: words))
    }

    func run(_ call: any NounCall, as name: String, says: Bool = false) async {
        guard let api = model?.runs.api else { return }
        let answer = await api.answer(call, as: name)
        if answer.code != 0, let line = answer.errors.split(separator: "\n").last { model?.toast(.failure(String(line))) }
        if answer.code == 0, says, let line = answer.output.split(separator: "\n").last { say(String(line)) }
        await read()
    }
}
