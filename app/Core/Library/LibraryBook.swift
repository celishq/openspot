import Foundation
import Observation

@MainActor
@Observable
public final class LibraryBook {
    public internal(set) var picked: String?
    public private(set) var pickedItem: LibraryListItem?
    public private(set) var marked: [String] = []
    public private(set) var chosen: Set<String> = []
    public private(set) var choice = LibraryChoice()
    public private(set) var overview = LibraryOverview()
    @ObservationIgnored private var isCleared = false
    @ObservationIgnored private var installing: Set<String> = []
    public private(set) var session = LibrarySession()
    @ObservationIgnored private var anchor: String?
    @ObservationIgnored var rows: [String: CGRect] = [:]
    @ObservationIgnored var keptBounds: CGRect?
    public internal(set) var panelOrigin = CGPoint.zero
    @ObservationIgnored public internal(set) var place = LibraryPlace()
    @ObservationIgnored public internal(set) var keptColumns = LibraryColumns()
    @ObservationIgnored var paneMotion: Int?
    @ObservationIgnored var paneMotions = 0
    public internal(set) var shownColumns = LibraryColumns()
    public internal(set) var isFilled = false
    public internal(set) var isListShown = true
    public internal(set) var canvas = LibraryCanvas()
    @ObservationIgnored public private(set) var listStart = LibraryListStart.top
    public private(set) var listGoes = 0
    @ObservationIgnored var listOffset: CGFloat?
    @ObservationIgnored private var wasOpen = false
    public internal(set) var query = ""
    public internal(set) var isSearching = false
    public internal(set) var title = "Library"

    public var shownTitle: String {
        pickedItem?.title ?? title
    }
    public internal(set) var searchFocus = 0
    @ObservationIgnored var found = LibraryFound.none
    @ObservationIgnored private var sections: [LibraryGroup] = []
    @ObservationIgnored var shownAll: Set<String> = []
    @ObservationIgnored var settingsIndex = SettingsIndex()
    public private(set) var groups: [LibraryGroup] = []
    public private(set) var items: [LibraryListItem] = []
    public private(set) var isEmpty = true
    public internal(set) var canGoBack = false
    public internal(set) var canGoForward = false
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
    @ObservationIgnored private var stores: [StoreShelf] = []
    @ObservationIgnored var back: [LibraryStop] = []
    @ObservationIgnored var here: LibraryStop?
    @ObservationIgnored var forward: [LibraryStop] = []
    @ObservationIgnored var subpage: (owner: String, page: SettingsPage)?
    @ObservationIgnored var isPickStale = false
    @ObservationIgnored var yours = SearchList<LibraryListItem>()
    @ObservationIgnored var offered = SearchList<LibraryListItem>()
    @ObservationIgnored private var pinned: [LibraryListItem] = []
    @ObservationIgnored var pins = SearchList<LibraryListItem>()
    @ObservationIgnored var followsSearch = false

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

    @discardableResult
    func take(installed nextInstalled: [LibraryListItem], store nextStore: [LibraryListItem], pinned nextPinned: [LibraryListItem] = [], stores nextStores: [StoreShelf] = []) -> Bool {
        if nextInstalled != installed || nextStore != store || nextPinned != pinned || nextStores != stores {
            stores = nextStores
            if nextInstalled != installed {
                yours = SearchList(nextInstalled, text: { Self.text(of: $0) })
                LibraryMeter.meter?.listBuilds += 1
                installed = nextInstalled
            }
            if nextStore != store {
                offered = SearchList(nextStore, text: { Self.text(of: $0) })
                LibraryMeter.meter?.listBuilds += 1
                store = nextStore
            }
            if nextPinned != pinned {
                pins = SearchList(nextPinned, text: { Self.text(of: $0) })
                LibraryMeter.meter?.listBuilds += 1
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

    private func go(to start: LibraryListStart) {
        listStart = start
        listGoes += 1
    }

    public func keep(listOffset offset: CGFloat) {
        listOffset = offset
    }

    func reopen(in next: LibrarySession, at home: LibraryTab) {
        if home != tab {
            let state = take(tab: home)
            if picked != state.picked { picked = state.picked }
        }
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
        let start = listOffset.map(LibraryListStart.init(kept:)) ?? .top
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

    private func take(tab next: LibraryTab) -> LibraryTabState {
        kept[tab] = LibraryTabState(picked: picked, listOffset: listOffset, folded: folded)
        let state = kept[next] ?? LibraryTabState()
        tab = next
        folded = state.folded
        listOffset = state.listOffset
        return state
    }

    private func turn(to next: LibraryTab) {
        followsSearch = false
        let state = take(tab: next)
        reshelve()
        regroup()
        let chosen = state.picked.flatMap { id in items.contains { $0.id == id } ? id : nil } ?? firstListed
        if chosen != picked { picked = chosen }
        anchor = picked
        mark([])
        let start = state.listOffset.map(LibraryListStart.init(kept:)) ?? .top
        go(to: start)
        settle()
    }

    func open(picking id: String? = nil, in home: LibraryTab = .library, fromTop: Bool = false) {
        let last = leave()
        land(on: home, picking: id, start: fromTop ? .top : id.map(LibraryListStart.row))
        record(from: last)
    }

    func land(on home: LibraryTab, picking id: String?, start: LibraryListStart?) {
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

    var firstListed: String? {
        let ids = Set(pinned.map(\.id))
        return (items.first { !ids.contains($0.id) } ?? items.first)?.id
    }

    private func reshelve() {
        LibraryMeter.meter?.shelves += 1
        let listed: [LibraryGroup]
        switch tab {
        case .library:
            listed = [
                LibraryGroup(title: "Needs You", items: installed.filter(\.needsYou), isCounted: true),
                LibraryGroup(updates: installed.filter { heldUpdates.contains($0.id) && !$0.needsYou }),
            ] + grouping.groups(of: installed.filter { !$0.needsYou && !heldUpdates.contains($0.id) })
        case .store:
            listed = LibraryShelf.groups(of: store, updates: heldUpdates, stores: stores)
        }
        let pins = tab != .library || pinned.isEmpty ? [] : [LibraryGroup(id: LibraryGroup.pinned, title: "Openspot", items: pinned)]
        sections = pins + listed.filter { !$0.items.isEmpty || $0.state != nil }
        let updates = installed.filter(\.hasUpdate).count
        if updates != updateCount { updateCount = updates }
        let nextOverview = LibraryOverview(installed: installed, store: store)
        if nextOverview != overview { overview = nextOverview }
    }

    func regroup() {
        let settings = tab == .library && isSearching ? [LibraryGroup(title: LibraryGroup.settings, items: found.settings).narrowed(to: found.settings, of: found.settingsCount)] : []
        let shown = ((isSearching ? sections.map(narrowed) : sections) + settings).filter { !$0.items.isEmpty || !isSearching && $0.state != nil }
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

    private func holdUpdates() {
        heldUpdates.formUnion((installed + store).filter(\.hasUpdate).map(\.id))
    }

    private func unfold(_ id: String?) {
        guard let id, let group = groups.first(where: { $0.isFolded && $0.items.contains { $0.id == id } }) else { return }
        fold(group.id)
    }

    func close() {
        session.end()
    }

    @discardableResult
    func settle() -> Bool {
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
