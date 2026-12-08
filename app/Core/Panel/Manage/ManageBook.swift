import Foundation
import Observation

@MainActor
@Observable
public final class ManageBook {
    public private(set) var place = ManagePlace.installed
    public private(set) var picked: String?
    public private(set) var pickedItem: ManageItem?
    public private(set) var marked: [String] = []
    public private(set) var chosen: Set<String> = []
    public private(set) var choice = ManageChoice()
    public private(set) var tab = ManageTab.settings
    public private(set) var places: [ManagePlace] = ManageBook.places(of: [:])
    public private(set) var foldsSources = false
    public let light = ManageLight()
    @ObservationIgnored var hasListFocus = false
    @ObservationIgnored var menuRow: CGRect?
    @ObservationIgnored var menuPointer: CGPoint?
    @ObservationIgnored var drag: ManageDrag?
    @ObservationIgnored var dropped: (id: String, cell: PanelCell)?
    @ObservationIgnored private var anchor: String?
    @ObservationIgnored private var rows: [String: CGRect] = [:]
    @ObservationIgnored private var keptBounds: CGRect?
    public private(set) var panelOrigin = CGPoint.zero
    @ObservationIgnored public internal(set) var columns = LibraryColumns()
    public private(set) var isPaneShown = true
    public private(set) var paneWidth = SpotTokens.libraryPaneWidth
    public private(set) var opened: String?
    public private(set) var hidesInspector = false
    public private(set) var query = ""
    public private(set) var found = ManageFound.none
    public private(set) var groups: [ManageGroup] = []
    public private(set) var items: [ManageItem] = []
    public private(set) var isEmpty = true
    public private(set) var canGoBack = false
    public private(set) var canGoForward = false
    private var layouts: [ManagePlace: ManageLayout] = [:]
    private var groupings: [ManagePlace: ManageGrouping] = [:]
    @ObservationIgnored private var folded: Set<String> = []
    private var lists: [ManagePlace: [ManageItem]] = [:]
    @ObservationIgnored private var back: [ManageStop] = []
    @ObservationIgnored private var forward: [ManageStop] = []
    @ObservationIgnored private var yours = SearchList<ManageItem>()
    @ObservationIgnored private var offered = SearchList<ManageItem>()
    @ObservationIgnored private var catalogue = SearchList<ManageItem>()
    @ObservationIgnored private var pinned: [ManageItem] = []
    @ObservationIgnored private var pins = SearchList<ManageItem>()

    public init() {}

    public func items(of place: ManagePlace) -> [ManageItem] {
        lists[place] ?? []
    }

    public var isSearching: Bool {
        !query.isEmpty
    }

    public func layout(of place: ManagePlace) -> ManageLayout {
        layouts[place] ?? place.firstLayout
    }

    public var layout: ManageLayout {
        layout(of: place)
    }

    public var shownLayout: ManageLayout {
        isSearching ? .list : layout
    }

    public func grouping(of place: ManagePlace) -> ManageGrouping {
        groupings[place] ?? place.firstGrouping
    }

    public var grouping: ManageGrouping {
        grouping(of: place)
    }

    public var showsInspector: Bool {
        !hidesInspector && opened == nil
    }

    public func keep(row id: String, at rect: CGRect?) {
        rows[id] = rect
    }

    public func keep(bounds rect: CGRect) {
        keptBounds = rect
    }

    func take(_ next: LibraryColumns) {
        columns = next
        if next.isPaneShown != isPaneShown { isPaneShown = next.isPaneShown }
        if next.pane != paneWidth { paneWidth = next.pane }
        foldSources()
    }

    func keep(list width: CGFloat) {
        columns.list = width
        foldSources()
    }

    private func foldSources() {
        let folds = (columns.list ?? .infinity) < SpotTokens.manageToolbarRoom + CGFloat(places.count) * SpotTokens.manageSwitchWidth
        if folds != foldsSources { foldsSources = folds }
    }

    func fit(pane width: CGFloat) {
        columns.pane = width
        if width != paneWidth { paneWidth = width }
    }

    func showPane(_ isShown: Bool) {
        columns.isPaneShown = isShown
        if isShown != isPaneShown { isPaneShown = isShown }
    }

    public func keep(panelOrigin origin: CGPoint) {
        if origin != panelOrigin { panelOrigin = origin }
    }

    public var bounds: CGRect? {
        keptBounds.map(onPanel)
    }

    func row(at point: CGPoint) -> String? {
        let inWindow = CGPoint(x: point.x + panelOrigin.x, y: point.y + panelOrigin.y)
        return items.first { rows[$0.id]?.contains(inWindow) == true }?.id
    }

    func rect(ofRow id: String) -> CGRect? {
        rows[id].map(onPanel)
    }

    func toolbarFoot(at click: CGPoint) -> CGRect {
        CGRect(x: click.x, y: -panelOrigin.y, width: 0, height: SpotTokens.manageToolbar)
    }

    private func onPanel(_ rect: CGRect) -> CGRect {
        rect.offsetBy(dx: -panelOrigin.x, dy: -panelOrigin.y)
    }

    @discardableResult
    func take(_ next: [ManagePlace: [ManageItem]], pinned nextPinned: [ManageItem] = []) -> Bool {
        if next != lists || nextPinned != pinned {
            if next[.installed] != lists[.installed] { yours = SearchList((next[.installed] ?? []).filter { $0.spot != nil }, text: { Self.text(of: $0) }) }
            if next[.store] != lists[.store] {
                offered = SearchList((next[.store] ?? []).filter { !$0.isInstalled }, text: { Self.text(of: $0) })
                catalogue = SearchList(next[.store] ?? [], text: { Self.text(of: $0) })
            }
            lists = next
            if nextPinned != pinned { pins = SearchList(nextPinned, text: { Self.text(of: $0) }) }
            pinned = nextPinned
            regroup()
        }
        let shown = Self.places(of: next)
        if shown != places {
            places = shown
            foldSources()
        }
        let listed = Set(next.values.flatMap { $0.map(\.id) })
        rows = rows.filter { listed.contains($0.key) }
        mark(marked.filter { id in items.contains { $0.id == id } })
        return settle()
    }

    func open(_ next: ManagePlace, picking id: String? = nil, tab nextTab: ManageTab = .settings) {
        let last = stop
        if next != place { place = next }
        if nextTab != tab { tab = nextTab }
        if !query.isEmpty { query = "" }
        if found != .none { found = .none }
        let shown = nextTab == .about ? id : nil
        if shown != opened { opened = shown }
        visit(from: last)
        regroup()
        let chosen = id ?? firstListed
        if chosen != picked { picked = chosen }
        anchor = chosen
        mark([])
        settle()
    }

    @discardableResult
    func pick(_ id: String) -> Bool {
        guard id != picked || !marked.isEmpty, items.contains(where: { $0.id == id }) else { return false }
        anchor = id
        mark([])
        return show(id)
    }

    @discardableResult
    func toggle(_ id: String) -> Bool {
        guard items.contains(where: { $0.id == id }) else { return false }
        var next = marked.isEmpty ? picked.map { [$0] } ?? [] : marked
        anchor = id
        if let index = next.firstIndex(of: id) {
            next.remove(at: index)
            mark(next)
            return next.last.map { show($0) } ?? false
        }
        mark(next + [id])
        return show(id)
    }

    @discardableResult
    func extend(to id: String) -> Bool {
        let list = items.map(\.id)
        guard let end = list.firstIndex(of: id) else { return false }
        let start = (anchor ?? picked).flatMap { list.firstIndex(of: $0) } ?? end
        mark(Array(list[min(start, end)...max(start, end)]))
        return show(id)
    }

    @discardableResult
    func fold(_ id: String) -> Bool {
        guard groups.contains(where: { $0.id == id && !$0.title.isEmpty }) else { return false }
        if folded.contains(id) { folded.remove(id) } else { folded.insert(id) }
        regroup()
        return true
    }

    @discardableResult
    func move(by step: Int) -> Bool {
        let list = groups.filter { !$0.isFolded }.flatMap(\.items).map(\.id)
        guard !list.isEmpty else { return false }
        let index = picked.flatMap { list.firstIndex(of: $0) } ?? 0
        return pick(list[min(max(index + step, 0), list.count - 1)])
    }

    @discardableResult
    func show(_ next: ManageTab) -> Bool {
        guard next != tab, pickedItem?.isYours == true else { return false }
        tab = next
        return true
    }

    var chosenItems: [ManageItem] {
        let list = items
        guard !marked.isEmpty else { return list.filter { $0.id == picked } }
        return marked.compactMap { id in list.first { $0.id == id } }
    }

    private func show(_ id: String) -> Bool {
        guard id != picked else {
            settle()
            return false
        }
        picked = id
        if tab != .settings { tab = .settings }
        settle()
        return true
    }

    private func mark(_ next: [String]) {
        let kept = next.count > 1 ? next : []
        if kept != marked { marked = kept }
    }

    @discardableResult
    func show(_ next: ManageLayout) -> Bool {
        guard next != layout else { return false }
        layouts[place] = next
        if opened != nil { opened = nil }
        return true
    }

    @discardableResult
    func show(_ next: ManageGrouping) -> Bool {
        guard next != grouping else { return false }
        groupings[place] = next
        regroup()
        settle()
        return true
    }

    @discardableResult
    func openItem(_ id: String) -> Bool {
        guard items.contains(where: { $0.id == id }) else { return false }
        let last = stop
        if opened != id { opened = id }
        if picked != id { picked = id }
        if tab != .settings { tab = .settings }
        visit(from: last)
        settle()
        return true
    }

    @discardableResult
    func closeItem() -> Bool {
        guard opened != nil else { return false }
        let last = stop
        opened = nil
        visit(from: last)
        return true
    }

    @discardableResult
    func goBack() -> Bool {
        guard let next = back.popLast() else { return false }
        forward.append(stop)
        go(to: next)
        return true
    }

    @discardableResult
    func goForward() -> Bool {
        guard let next = forward.popLast() else { return false }
        back.append(stop)
        go(to: next)
        return true
    }

    func forgetTrail() {
        back = []
        forward = []
        takeTrail()
    }

    private var stop: ManageStop {
        ManageStop(place: place, opened: opened, tab: tab)
    }

    private func visit(from last: ManageStop) {
        guard last != stop else { return }
        back.append(last)
        forward = []
        takeTrail()
    }

    private func go(to next: ManageStop) {
        if next.place != place { place = next.place }
        if next.tab != tab { tab = next.tab }
        if next.opened != opened { opened = next.opened }
        if !query.isEmpty { query = "" }
        if found != .none { found = .none }
        regroup()
        if let id = next.opened, id != picked { picked = id }
        anchor = picked
        mark([])
        settle()
        takeTrail()
    }

    private func takeTrail() {
        if canGoBack == back.isEmpty { canGoBack = !back.isEmpty }
        if canGoForward == forward.isEmpty { canGoForward = !forward.isEmpty }
    }

    private var firstListed: String? {
        let ids = Set(pinned.map(\.id))
        return (items.first { !ids.contains($0.id) } ?? items.first)?.id
    }

    private func regroup() {
        let listed = isSearching
            ? [ManageGroup(title: ManageLocation.yours.title, items: found.yours), ManageGroup(title: ManageLocation.store.title, items: found.store), ManageGroup(title: "Settings", items: found.settings)]
            : grouping.groups(of: items(of: place)) + (place == .installed ? [ManageGroup(title: "Store", items: items(of: .store).filter { !$0.isInstalled })] : [])
        let shown = listed.filter { !$0.items.isEmpty }
        let shownPins = isSearching ? found.pinned : pinned
        let next = ((shownPins.isEmpty ? [] : [ManageGroup(id: "pinned", title: "Openspot", items: shownPins)]) + shown).map { group in
            var group = group
            group.isFolded = !group.title.isEmpty && folded.contains(group.id)
            return group
        }
        if next != groups { groups = next }
        let flat = next.flatMap(\.items)
        if flat != items { items = flat }
        if shown.isEmpty != isEmpty { isEmpty = shown.isEmpty }
    }

    func toggleInspector() {
        hidesInspector.toggle()
    }

    @discardableResult
    func search(_ text: String, rows: [SettingRow]) -> Bool {
        guard text != query else { return false }
        query = text
        if opened != nil { opened = nil }
        var next: ManageFound
        if isSearching {
            let words = SearchQuery(text: text)
            switch place {
            case .installed:
                let settings = rows.map { ManageItem(id: $0.item, kind: .row($0), title: $0.title, line: $0.name) }
                next = ManageFound(yours: yours.matching(words), store: offered.matching(words), settings: settings)
            case .store:
                next = ManageFound(yours: [], store: catalogue.matching(words), settings: [])
            case .running, .needsYou, .updates:
                let ids = Set(items(of: place).map(\.id))
                next = ManageFound(yours: yours.matching(words).filter { ids.contains($0.id) }, store: [], settings: [])
            }
            let matched = Set(pins.matching(words).map(\.id))
            next.pinned = pinned.filter { matched.contains($0.id) }
        } else {
            next = .none
        }
        if next != found { found = next }
        regroup()
        let first = firstListed
        if first != picked { picked = first }
        settle()
        return true
    }

    @discardableResult
    private func settle() -> Bool {
        let list = items
        var moved = false
        if !list.isEmpty, !list.contains(where: { $0.id == picked }) {
            picked = list.first?.id
            moved = true
        }
        let item = list.first { $0.id == picked }
        if item != pickedItem { pickedItem = item }
        let nextChosen = marked.isEmpty ? Set(picked.map { [$0] } ?? []) : Set(marked)
        if nextChosen != chosen { chosen = nextChosen }
        let nextChoice = ManageChoice(chosenItems)
        if nextChoice != choice { choice = nextChoice }
        return moved
    }

    private static func text(of item: ManageItem) -> SearchText {
        SearchText(title: item.title, subtitle: item.line)
    }

    private static func places(of lists: [ManagePlace: [ManageItem]]) -> [ManagePlace] {
        ManagePlace.allCases.filter { place in
            !place.isSmart || lists[place]?.isEmpty == false
        }
    }
}
