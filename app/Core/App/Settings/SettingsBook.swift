import Foundation
import Observation

@MainActor
@Observable
public final class SettingsBook {
    public private(set) var access = AccessFacts()
    public private(set) var spots = SpotStandings()
    public private(set) var rows = SettingRows()
    public private(set) var looks: [ListedTheme] = []
    public private(set) var account: AccountStatus?
    public private(set) var author: Author?
    private var settledAuthor: String?

    public var isAuthorSettled: Bool {
        author.map { $0.account == settledAuthor } ?? false
    }
    public private(set) var index = SettingsIndex()
    public private(set) var trail = PageTrail(SettingsStop(page: .general, mark: .general))
    public private(set) var found = SettingsIndex.Found.none
    public private(set) var shownSpots: [SpotStanding] = []
    @ObservationIgnored private var lastSpot: String?
    public private(set) var query = "" {
        didSet { if query != oldValue { match() } }
    }
    public private(set) var target: String?
    public private(set) var recording: String?
    public internal(set) var note: SettingsNote?
    private var clashCounts: [String: Int] = [:]
    var pending: [String: String] = [:]
    public private(set) var isOpen = false
    @ObservationIgnored weak var model: SpotsModel?
    @ObservationIgnored public let undo = UndoManager()
    @ObservationIgnored public internal(set) var searchRows = ItemList()
    @ObservationIgnored var rowsRead: Task<Void, Never>?
    @ObservationIgnored private var landing: SettingsPlace?
    @ObservationIgnored private var reading: Task<Void, Never>?
    @ObservationIgnored private var readID = 0
    @ObservationIgnored private var building: Task<Void, Never>?
    @ObservationIgnored var copiedWords: ClipboardLoan?

    public init() {}

    public var isSearching: Bool {
        !query.trimmingCharacters(in: .whitespaces).isEmpty
    }

    public var page: SettingsPage {
        trail.now.page
    }

    public var mark: SettingsPage {
        trail.now.mark
    }

    public var title: String {
        guard query.isEmpty else { return "Search" }
        if case .accessOf(let id) = page { return "\(title(of: mark)) › \(id.title)" }
        return title(of: page)
    }

    private func title(of page: SettingsPage) -> String {
        switch page {
        case .top(let section): section.title
        case .account: "Account"
        case .accessOf(let id): id.title
        case .spotOf(let id): spots.standing(id)?.title ?? id
        }
    }

    private func match() {
        let next = isSearching ? index.matching(query) : .none
        if next != found { found = next }
        let ids = Set(next.standings.map(\.id) + next.rows.map(\.spot))
        let shown = isSearching ? spots.all.filter { ids.contains($0.id) } : spots.all
        if shown != shownSpots { shownSpots = shown }
    }

    public func value(of row: SettingRow) -> SettingValue {
        if pending[row.item] == nil, row.spot == ReservedSetting.appSpot, row.value == SettingRow.unreadValue { return .unread }
        let text = pending[row.item] ?? row.value
        return SettingValue(text.flatMap { $0.isEmpty && (row.kind != .files || row.default == nil) ? nil : $0 } ?? row.default ?? "", of: row.kind)
    }

    func open(at place: SettingsPlace?) {
        isOpen = true
        if let place {
            land(place)
            landing = lacks(place) ? place : nil
        }
        refresh()
    }

    public func closed() {
        isOpen = false
        recording = nil
        landing = nil
        reading?.cancel()
        reading = nil
        building?.cancel()
        building = nil
    }

    public func refresh(_ scope: SystemFacts.Scope = .all) {
        guard isOpen, scope == .all || !isReading, let api = model?.runs.api else { return }
        build()
        startReading(api.system.reads(scope, in: api))
    }

    func rebuild() {
        guard isOpen else { return }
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
        if !pending.isEmpty { pending = [:] }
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
            take(built.facts, index: built.index)
            if let account = built.facts.account, let id = account.id {
                let places = model.files
                let read = await Task.detached(priority: .userInitiated) { places.readAuthor(account: id, handle: account.handle) }.value
                guard !Task.isCancelled else { return }
                if read != author { author = read }
                if read.isConfirmed || read.handle == nil, settledAuthor != id { settledAuthor = id }
                Task { [weak self] in
                    await Task.detached(priority: .utility) { await places.refreshHandle(of: id, handle: account.handle) }.value
                    let checked = await Task.detached(priority: .utility) { places.readAuthor(account: id, handle: account.handle) }.value
                    guard let self else { return }
                    if checked != author { author = checked }
                    if settledAuthor != id { settledAuthor = id }
                }
            }
            if let place = landing {
                landing = nil
                land(place)
                model.settingsLanded()
            }
        }
    }

    @concurrent
    private nonisolated static func facts(_ basis: SettingsBasis, api: CommandAPI) async -> (facts: SettingsFacts, index: SettingsIndex) {
        let facts = SettingsFacts(basis, system: api.system.facts, in: api)
        return (facts, SettingsIndex(accesses: facts.access.all, standings: facts.spots.all, rows: facts.rows.all))
    }

    private func lacks(_ place: SettingsPlace) -> Bool {
        switch place {
        case .row(let item): rows.row(item) == nil
        case .page(.spotOf(let id)): spots.standing(id) == nil
        case .search, .page: false
        }
    }

    private func take(_ next: SettingsFacts, index nextIndex: SettingsIndex) {
        let isIndexed = next.access == access && next.spots == spots && next.rows == rows
        if next.access != access { access = next.access }
        if next.spots != spots {
            spots = next.spots
            model?.takeManageItems()
        }
        if next.rows != rows { rows = next.rows }
        if next.looks != looks { looks = next.looks }
        if next.account != account { account = next.account }
        if !isIndexed {
            index = nextIndex
            match()
        }
        take(rows: rows.all)
    }

    public var tabs: [SettingsTab] {
        [.account] + SettingsPage.Section.allCases.filter { $0 != .attention || !spots.waiting.isEmpty }.map { .section($0) } + (shownSpots.isEmpty ? [] : [.spots])
    }

    public func go(tab: SettingsTab) {
        switch tab {
        case .account: go(.account)
        case .section(let section): go(.top(section))
        case .spots:
            guard let id = shownSpots.first(where: { $0.id == lastSpot })?.id ?? shownSpots.first?.id else { return }
            go(.spotOf(id))
        }
    }

    public func go(_ next: SettingsPage) {
        guard next != page || !query.isEmpty else { return }
        let remembers = query.isEmpty
        query = ""
        recording = nil
        target = nil
        if case .spotOf(let id) = next { lastSpot = id }
        trail.go(trail.now.value.going(to: next), remembers: remembers)
    }

    public func goBack() {
        recording = nil
        target = nil
        trail.goBack()
    }

    public func goForward() {
        recording = nil
        target = nil
        trail.goForward()
    }

    public func search(_ text: String) {
        guard text != query else { return }
        query = text
    }

    public func land(_ place: SettingsPlace) {
        query = ""
        recording = nil
        target = nil
        switch place {
        case .row(let item):
            guard let row = rows.row(item) else { return trail.land(.landing(on: .general)) }
            reveal(row)
        case .search(let words):
            trail.land(.landing(on: page))
            query = words
        case .page(.spotOf(let id)) where spots.standing(id) == nil && !rows.rows(of: id).isEmpty:
            trail.land(.landing(on: .general))
        case .page(let page):
            trail.land(.landing(on: page))
        }
    }

    public func reveal(_ row: SettingRow) {
        land(.page(row.spot == ReservedSetting.appSpot ? .top(row.section ?? .general) : spots.standing(row.spot) == nil ? .general : .spotOf(row.spot)))
        target = row.item
    }

    public func point(at row: SettingRow) {
        target = row.item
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
        guard modifiers.contains(where: { ["cmd", "ctrl", "option"].contains($0) }) else {
            note = SettingsNote(words: "Add ⌘, ⌥ or ⌃ to the key")
            return true
        }
        recording = nil
        let value = (modifiers + [name]).joined(separator: "+")
        Task { await set(row, to: value) }
        return true
    }

    @discardableResult
    public func recordTap(_ modifier: Shortcut.Modifiers) -> Bool {
        guard let id = recording, let row = rows.row(id), row.spot != ReservedSetting.appSpot, let word = modifier.word else { return false }
        recording = nil
        Task { await set(row, to: word) }
        return true
    }

    public func set(_ row: SettingRow, to value: String) async {
        remember([row], named: row.title)
        await write(row, to: value)
        if row.kind == .key, rows.clashing.contains(row.item) { clashCounts[row.item, default: 0] += 1 }
    }

    public func clashes(of item: String) -> Int {
        clashCounts[item] ?? 0
    }

    func write(_ row: SettingRow, to value: String) async {
        pending[row.item] = value
        await run(SettingCall.setting(row.spot, row.key, to: value.isEmpty ? nil : value), as: "setting set")
    }

    public func set(_ row: SettingRow, on isOn: Bool) async {
        await set(row, to: String(isOn))
    }

    public func items(of row: SettingRow) -> [String] {
        value(of: row).items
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
        await run(SettingCall.removing(row.spot, row.key), as: "setting remove")
    }

    public func use(theme name: String) async {
        remember(theme: looks.first(where: \.isUsed)?.name)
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

    public func allow(_ spot: String) async {
        await run(AccessCall.grant(spot, end: false), as: "access grant")
    }

    public func review(_ spot: String, use: SpotUse) async {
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
