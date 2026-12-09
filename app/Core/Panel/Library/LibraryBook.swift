import Foundation
import Observation

@MainActor
@Observable
public final class LibraryBook {
    public private(set) var picked: String?
    public private(set) var pickedItem: LibraryListItem?
    public private(set) var marked: [String] = []
    public private(set) var chosen: Set<String> = []
    public private(set) var choice = LibraryChoice()
    public private(set) var overview = LibraryOverview()
    @ObservationIgnored private var isCleared = false
    @ObservationIgnored private var installing: Set<String> = []
    public private(set) var session = LibrarySession()
    @ObservationIgnored private var anchor: String?
    @ObservationIgnored private var rows: [String: CGRect] = [:]
    @ObservationIgnored private var keptBounds: CGRect?
    public private(set) var panelOrigin = CGPoint.zero
    @ObservationIgnored public private(set) var place = LibraryPlace()
    public private(set) var hidesOnDrop = false
    @ObservationIgnored public private(set) var columns = LibraryColumns()
    @ObservationIgnored private var paneMotion: Int?
    @ObservationIgnored private var paneMotions = 0
    public private(set) var isPaneShown = true
    public private(set) var isListShown = true
    public private(set) var paneWidth = LibraryColumns.paneWidths.lowerBound
    public private(set) var canvas = LibraryCanvas()
    public private(set) var scale: CGFloat = 1
    @ObservationIgnored public private(set) var listStart = LibraryListStart.top
    public private(set) var listGoes = 0
    @ObservationIgnored private var listOffset: CGFloat?
    @ObservationIgnored private var wasOpen = false
    public private(set) var query = ""
    public private(set) var isSearching = false
    public private(set) var title = "Library"
    public private(set) var searchFocus = 0
    @ObservationIgnored private var found = LibraryFound.none
    @ObservationIgnored private var sections: [LibraryGroup] = []
    @ObservationIgnored private var shownAll: Set<String> = []
    @ObservationIgnored private var settingsIndex = SettingsIndex()
    public private(set) var groups: [LibraryGroup] = []
    public private(set) var items: [LibraryListItem] = []
    public private(set) var isEmpty = true
    public private(set) var canGoBack = false
    public private(set) var canGoForward = false
    public private(set) var layout = LibraryLayout.list
    public private(set) var grouping = LibraryGrouping.panel
    public private(set) var tab = LibraryTab.library
    public private(set) var updateCount = 0
    public private(set) var elsewhere: LibraryElsewhere?
    @ObservationIgnored private var kept: [LibraryTab: LibraryTabState] = [:]
    @ObservationIgnored private var folded: Set<String> = []
    @ObservationIgnored private var heldUpdates: Set<String> = []
    public private(set) var installed: [LibraryListItem] = []
    public private(set) var store: [LibraryListItem] = []
    @ObservationIgnored private var back: [LibraryStop] = []
    @ObservationIgnored private var here: LibraryStop?
    @ObservationIgnored private var forward: [LibraryStop] = []
    @ObservationIgnored private var subpage: (owner: String, page: SettingsPage)?
    @ObservationIgnored private(set) var isPickStale = false
    @ObservationIgnored private var yours = SearchList<LibraryListItem>()
    @ObservationIgnored private var offered = SearchList<LibraryListItem>()
    @ObservationIgnored private var pinned: [LibraryListItem] = []
    @ObservationIgnored private var pins = SearchList<LibraryListItem>()
    @ObservationIgnored var meter = LibraryMeter()
    @ObservationIgnored private var followsSearch = false

    public init() {}

    public var shownLayout: LibraryLayout {
        isSearching ? .list : layout
    }

    func install(_ id: String, _ isOn: Bool) {
        if isOn { installing.insert(id) } else { installing.remove(id) }
        settle()
    }

    public func keep(row id: String, at rect: CGRect?) {
        rows[id] = rect
    }

    public func keep(bounds rect: CGRect) {
        keptBounds = rect
    }

    func take(_ next: LibraryColumns) {
        paneMotion = nil
        lay(next)
    }

    func keep(list width: CGFloat) {
        guard paneMotion == nil, width > 0 else { return }
        columns.list = width
    }

    func keep(pane width: CGFloat) {
        guard paneMotion == nil, isPaneShown, width > 0 else { return }
        columns.pane = width
    }

    func keep(canvas pane: CGRect) {
        guard paneMotion == nil, isPaneShown, pane.width > 0, pane.height > 0 else { return }
        place.view = pane
        lay(LibraryCanvas(pane: pane.size, zoom: columns.zoom))
    }

    func fitCanvas() {
        lay(LibraryCanvas(pane: canvas.pane, zoom: columns.zoom))
    }

    func zoom(_ zoom: LibraryZoom) {
        columns.zoom = zoom
        fitCanvas()
    }

    private func lay(_ next: LibraryCanvas) {
        if next != canvas { canvas = next }
        place.canvas = next.content
        guard next.scale != scale else { return }
        scale = next.scale
        place.scale = next.scale
        keep(panelCorner: place.corner)
    }

    func paneHolds(_ point: CGPoint) -> Bool {
        place.view.isEmpty || place.view.contains(CGPoint(x: panelOrigin.x + point.x * scale, y: panelOrigin.y + point.y * scale))
    }

    public func panelPoint(of point: CGPoint) -> CGPoint {
        CGPoint(x: (point.x - panelOrigin.x) / scale, y: (point.y - panelOrigin.y) / scale)
    }

    func showPane(_ isShown: Bool) -> Int {
        paneMotions += 1
        paneMotion = paneMotions
        var next = columns
        next.isPaneShown = isShown
        lay(next)
        return paneMotions
    }

    func settlePane(_ motion: Int? = nil) {
        guard motion == nil || motion == paneMotion else { return }
        paneMotion = nil
    }

    private func lay(_ next: LibraryColumns) {
        columns = next
        if next.zoom != canvas.zoom { fitCanvas() }
        if next.isPaneShown != isPaneShown { isPaneShown = next.isPaneShown }
        if next.pane != paneWidth { paneWidth = next.pane }
    }

    func keep(window content: CGRect) {
        place.content = content
    }

    func keep(panelCorner corner: CGPoint) {
        place.corner = corner
        let origin = place.origin(at: scale)
        if origin != panelOrigin { panelOrigin = origin }
    }

    func showList(_ isShown: Bool) {
        if isShown != isListShown { isListShown = isShown }
    }

    func showHideDrop() {
        if !hidesOnDrop { hidesOnDrop = true }
    }

    public func dropArea(in content: CGSize) -> CGRect {
        let pane = isPaneShown ? paneWidth : 0
        let columns = CGRect(x: 0, y: 0, width: max(content.width - pane, 0), height: content.height)
        return columns.insetBy(dx: SpotTokens.libraryRowPadding, dy: SpotTokens.libraryRowPadding)
    }

    func endDrag() {
        if hidesOnDrop { hidesOnDrop = false }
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
        CGRect(x: click.x, y: -panelOrigin.y, width: 0, height: SpotTokens.libraryToolbar)
    }

    private func onPanel(_ rect: CGRect) -> CGRect {
        rect.offsetBy(dx: -panelOrigin.x, dy: -panelOrigin.y)
    }

    @discardableResult
    func take(installed nextInstalled: [LibraryListItem], store nextStore: [LibraryListItem], pinned nextPinned: [LibraryListItem] = []) -> Bool {
        if nextInstalled != installed || nextStore != store || nextPinned != pinned {
            if nextInstalled != installed {
                yours = SearchList(nextInstalled, text: { Self.text(of: $0) })
                meter.listBuilds += 1
                installed = nextInstalled
            }
            if nextStore != store {
                offered = SearchList(nextStore, text: { Self.text(of: $0) })
                meter.listBuilds += 1
                store = nextStore
            }
            if nextPinned != pinned {
                pins = SearchList(nextPinned, text: { Self.text(of: $0) })
                meter.listBuilds += 1
            }
            pinned = nextPinned
            holdUpdates()
            reshelve()
            regroup()
        }
        let listed = Set((installed + store + pinned).map(\.id))
        rows = rows.filter { listed.contains($0.key) }
        mark(marked.filter { id in items.contains { $0.id == id } })
        return settle()
    }

    public func searchTurn(of key: ActionKey, editing: LibraryEditing) -> LibrarySearchTurn? {
        guard !key.isCommand, editing != .text else { return nil }
        if key.name == "escape" { return query.isEmpty ? .close : .clear }
        if followsSearch, ["down", "up", "return"].contains(key.name) { return .follow }
        guard editing == .none, isListShown, key.name.count == 1, let typed = key.name.first, !typed.isWhitespace, !typed.isNewline else { return nil }
        return .focus
    }

    private func go(to start: LibraryListStart) {
        listStart = start
        listGoes += 1
    }

    func focusSearch() {
        searchFocus += 1
    }

    public func keep(listOffset offset: CGFloat) {
        listOffset = offset
    }

    func reopen(in next: LibrarySession) {
        session.end()
        session = next
        isPickStale = true
        followsSearch = false
        take(query: "")
        found = .none
        heldUpdates = []
        holdUpdates()
        reshelve()
        regroup()
        if !wasOpen || !items.isEmpty && !items.contains(where: { $0.id == picked }) { picked = firstListed }
        wasOpen = true
        anchor = picked
        mark([])
        let start = listOffset.map(LibraryListStart.offset) ?? .top
        go(to: start)
        settle()
    }

    @discardableResult
    func show(_ next: LibraryTab) -> Bool {
        guard next != tab else { return false }
        let last = leave()
        turn(to: next)
        record(from: last)
        return true
    }

    private func turn(to next: LibraryTab) {
        followsSearch = false
        kept[tab] = LibraryTabState(picked: picked, listOffset: listOffset, folded: folded)
        let state = kept[next] ?? LibraryTabState()
        tab = next
        folded = state.folded
        listOffset = state.listOffset
        reshelve()
        regroup()
        let chosen = state.picked.flatMap { id in items.contains { $0.id == id } ? id : nil } ?? firstListed
        if chosen != picked { picked = chosen }
        anchor = picked
        mark([])
        let start = state.listOffset.map(LibraryListStart.offset) ?? .top
        go(to: start)
        settle()
    }

    func open(picking id: String? = nil, in home: LibraryTab = .library) {
        let last = leave()
        land(on: home, picking: id, start: id.map(LibraryListStart.row))
        record(from: last)
    }

    private func land(on home: LibraryTab, picking id: String?, start: LibraryListStart?) {
        followsSearch = false
        if home != tab { turn(to: home) }
        take(query: "")
        found = .none
        regroup()
        unfold(id)
        let chosen = id ?? firstListed
        if chosen != picked { picked = chosen }
        anchor = chosen
        mark([])
        if let start { go(to: start) }
        settle()
    }

    var settingsPage: SettingsPage? {
        subpage.flatMap { $0.owner == picked ? $0.page : nil }
    }

    @discardableResult
    func go(to page: SettingsPage) -> Bool {
        guard let picked, page != settingsPage else { return false }
        let last = leave()
        subpage = (picked, page)
        isPickStale = true
        record(from: last)
        return true
    }

    @discardableResult
    func visit(_ id: String) -> Bool {
        let last = leave()
        if id == picked, marked.isEmpty, settingsPage != nil {
            subpage = nil
            isPickStale = true
            record(from: last)
            return true
        }
        let isShown = pick(id)
        record(from: last)
        return isShown
    }

    @discardableResult
    func pick(_ id: String) -> Bool {
        if items.contains(where: { $0.id == id }) { followsSearch = false }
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
    func choose(_ ids: Set<String>, isKey: Bool = false) -> Bool {
        if ids.isEmpty {
            guard picked != nil || !marked.isEmpty else { return false }
            followsSearch = false
            isCleared = true
            picked = nil
            anchor = nil
            mark([])
            settle()
            return true
        }
        if !isKey, ids.count == 1, let id = ids.first { return visit(id) }
        let list = items.map(\.id).filter(ids.contains)
        guard let last = list.last, ids != chosen else { return false }
        guard list.count > 1 else { return pick(last) }
        let next = list.first { !chosen.contains($0) } ?? picked.flatMap { list.contains($0) ? $0 : nil } ?? last
        anchor = next
        mark(list)
        return show(next)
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

    var chosenItems: [LibraryListItem] {
        let list = items
        guard !marked.isEmpty else { return list.filter { $0.id == picked } }
        return marked.compactMap { id in list.first { $0.id == id } }
    }

    private func show(_ id: String) -> Bool {
        followsSearch = false
        guard id != picked else {
            settle()
            return false
        }
        picked = id
        settle()
        return true
    }

    private func mark(_ next: [String]) {
        let kept = next.count > 1 ? next : []
        if kept != marked { marked = kept }
    }

    @discardableResult
    func show(_ next: LibraryLayout) -> Bool {
        guard next != layout else { return false }
        layout = next
        return true
    }

    @discardableResult
    func show(_ next: LibraryGrouping) -> Bool {
        guard next != grouping else { return false }
        grouping = next
        reshelve()
        regroup()
        settle()
        return true
    }

    @discardableResult
    func goBack() -> Bool {
        guard let next = back.popLast() else { return false }
        forward.append(leave())
        restore(next)
        return true
    }

    @discardableResult
    func goForward() -> Bool {
        guard let next = forward.popLast() else { return false }
        back.append(leave())
        restore(next)
        return true
    }

    func forgetTrail() {
        back = []
        forward = []
        here = stop
        takeTrail()
    }

    private var stop: LibraryStop {
        LibraryStop(tab: tab, picked: picked, page: settingsPage)
    }

    private func leave() -> LibraryStop {
        var left = here ?? stop
        left.listOffset = listOffset
        return left
    }

    private func record(from last: LibraryStop) {
        let next = stop
        here = next
        guard !last.isSame(as: next) else { return }
        back.append(last)
        forward = []
        takeTrail()
    }

    private func restore(_ next: LibraryStop) {
        land(on: next.tab, picking: next.picked, start: next.listOffset.map(LibraryListStart.offset) ?? next.picked.map(LibraryListStart.row))
        if next.listOffset != nil { listOffset = next.listOffset }
        subpage = next.page.flatMap { page in next.picked.map { ($0, page) } }
        isPickStale = true
        here = next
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

    private func reshelve() {
        meter.shelves += 1
        let listed: [LibraryGroup]
        switch tab {
        case .library:
            listed = [
                LibraryGroup(title: "Needs You", items: installed.filter(\.needsYou), isCounted: true),
                LibraryGroup(updates: installed.filter { heldUpdates.contains($0.id) && !$0.needsYou }),
            ] + grouping.groups(of: installed.filter { !$0.needsYou && !heldUpdates.contains($0.id) })
        case .store:
            listed = LibraryShelf.groups(of: store, updates: heldUpdates)
        }
        let pins = tab != .library || pinned.isEmpty ? [] : [LibraryGroup(id: LibraryGroup.pinned, title: "Openspot", items: pinned)]
        sections = pins + listed.filter { !$0.items.isEmpty }
        let updates = installed.filter(\.hasUpdate).count
        if updates != updateCount { updateCount = updates }
        let nextOverview = LibraryOverview(installed: installed, store: store)
        if nextOverview != overview { overview = nextOverview }
    }

    private func regroup() {
        let settings = tab == .library && isSearching ? [LibraryGroup(title: LibraryGroup.settings, items: found.settings).narrowed(to: found.settings, of: found.settingsCount)] : []
        let shown = ((isSearching ? sections.map(narrowed) : sections) + settings).filter { !$0.items.isEmpty }
        let next = shown.map { group in
            var group = group
            group.isFolded = !group.title.isEmpty && folded.contains(group.id)
            return group
        }
        let other = !isSearching ? 0 : tab == .library ? found.store.count : found.yours.count + found.settingsCount + found.pinned.count
        let nextElsewhere = other > 0 ? LibraryElsewhere(tab: tab == .library ? .store : .library, count: other) : nil
        if nextElsewhere != elsewhere { elsewhere = nextElsewhere }
        if next != groups { groups = next }
        let flat = next.flatMap(\.items)
        if flat != items { items = flat }
        let none = !next.contains { $0.id != LibraryGroup.pinned }
        if none != isEmpty { isEmpty = none }
    }

    private func narrowed(_ group: LibraryGroup) -> LibraryGroup {
        let ranks = found.ranks(of: group, in: tab)
        let matched = group.items.enumerated()
            .compactMap { offset, item in ranks[item.id].map { (tier: SearchQuery.tier(of: $0), rank: $0, offset: offset, item: item) } }
            .sorted { ($0.tier, $0.rank, $0.offset) < ($1.tier, $1.rank, $1.offset) }
        let shown = shownAll.contains(group.id) ? matched : Array(matched.prefix(SpotTokens.librarySearchPicks))
        return group.narrowed(to: shown.map(\.item), of: matched.count)
    }

    private func holdUpdates() {
        heldUpdates.formUnion((installed + store).filter(\.hasUpdate).map(\.id))
    }

    private func unfold(_ id: String?) {
        guard let id, let group = groups.first(where: { $0.isFolded && $0.items.contains { $0.id == id } }) else { return }
        fold(group.id)
    }

    @discardableResult
    func search(_ text: String, settings index: SettingsIndex) -> Bool {
        guard text != query else { return false }
        take(query: text)
        settingsIndex = index
        shownAll = []
        var next = LibraryFound.none
        if isSearching {
            let words = SearchQuery(text: text)
            meter.queryFolds += 1
            next.yours = yours.ranks(words) { $0.id }
            next.store = offered.ranks(words) { $0.id }
            next.pinned = pins.ranks(words) { $0.id }
            findSettings(words, in: &next)
        }
        found = next
        regroup()
        followsSearch = isSearching
        return true
    }

    func tookPick() {
        isPickStale = false
    }

    func close() {
        session.end()
        session = LibrarySession()
    }

    private func take(query text: String) {
        if text != query { query = text }
        if text.isEmpty == isSearching { isSearching = !text.isEmpty }
        retitle()
    }

    private func retitle() {
        let next = isSearching ? "Results" : "Library"
        if next != title { title = next }
    }

    @discardableResult
    func showAll(in group: String) -> Bool {
        guard isSearching, !shownAll.contains(group), groups.contains(where: { $0.id == group && $0.more > 0 }) else { return false }
        shownAll.insert(group)
        if group == LibraryGroup.settings { findSettings(SearchQuery(text: query), in: &found) }
        regroup()
        return true
    }

    private func findSettings(_ words: SearchQuery, in next: inout LibraryFound) {
        let count = shownAll.contains(LibraryGroup.settings) ? Int.max : SpotTokens.librarySearchPicks
        let rows = settingsIndex.rows(matching: words, count: count)
        meter.rowBuilds += rows.rows.count
        next.settings = rows.rows.map { LibraryListItem(id: $0.item, kind: .row($0), title: $0.title, line: $0.name) }
        next.settingsCount = rows.total
    }

    @discardableResult
    func followSearch() -> Bool {
        guard followsSearch else { return false }
        followsSearch = false
        let first = firstListed
        guard first != picked else { return false }
        picked = first
        settle()
        return true
    }

    @discardableResult
    private func settle() -> Bool {
        let list = items
        var moved = false
        if picked != nil { isCleared = false }
        if followsSearch, !list.contains(where: { $0.id == picked }) { return false }
        if !list.isEmpty, !isCleared, !list.contains(where: { $0.id == picked }) {
            picked = list.first?.id
            moved = true
        }
        var item = list.first { $0.id == picked }
        let isInstalling = item.map { installing.contains($0.id) } ?? false
        item?.isInstalling = isInstalling
        if item != pickedItem {
            pickedItem = item
            isPickStale = true
        }
        let nextChosen = marked.isEmpty ? Set(picked.map { [$0] } ?? []) : Set(marked)
        if nextChosen != chosen { chosen = nextChosen }
        let nextChoice = LibraryChoice(chosenItems)
        if nextChoice != choice { choice = nextChoice }
        return moved
    }

    private static func text(of item: LibraryListItem) -> SearchText {
        item.search ?? SearchText(title: item.title, subtitle: item.line)
    }
}
