import CoreGraphics
import Foundation
import Observation

@MainActor
@Observable
public final class HubBook {
    public internal(set) var picked: String?
    public private(set) var pickedItem: HubListItem?
    public private(set) var page = HubPage.overview
    public private(set) var pageItem: HubListItem?
    public internal(set) var proposals: [Proposal] = []
    public private(set) var marked: [String] = []
    public private(set) var chosen: Set<String> = []
    public private(set) var choice = HubChoice()
    public private(set) var overview = HubOverview()
    @ObservationIgnored private var isCleared = false
    @ObservationIgnored private var installing: Set<String> = []
    public private(set) var session = HubSession()
    @ObservationIgnored private var anchor: String?
    @ObservationIgnored private var listRows = HubListRows.none
    @ObservationIgnored private(set) var outline = HubOutline()
    @ObservationIgnored public private(set) var grid: TileLayout?
    @ObservationIgnored private(set) var detailsCard: (id: String, rect: CGRect)?
    @ObservationIgnored private var gridOrigin: () -> CGPoint = { .zero }
    @ObservationIgnored var keptBounds: CGRect?
    public internal(set) var panelOrigin = CGPoint.zero
    @ObservationIgnored var windowContent = CGRect.zero
    @ObservationIgnored var panelCorner = CGPoint.zero
    @ObservationIgnored public internal(set) var paneFrame = CGRect.zero
    @ObservationIgnored public internal(set) var keptColumns = HubColumns()
    @ObservationIgnored var paneMotion: Int?
    @ObservationIgnored var paneMotions = 0
    public internal(set) var shownColumns = HubColumns()
    public internal(set) var isListShown = true
    public internal(set) var canvas = HubCanvas()
    @ObservationIgnored public private(set) var listStart = HubListStart.top
    public private(set) var listGoes = 0
    @ObservationIgnored var listOffset: CGFloat?
    @ObservationIgnored private var wasOpen = false
    public internal(set) var query = ""
    public internal(set) var isSearching = false
    public internal(set) var title = "Hub"

    public var shownTitle: String {
        opening?.title ?? pageItem?.title ?? title
    }
    public internal(set) var searchFocus = 0
    @ObservationIgnored var found = HubFound.none
    @ObservationIgnored private var sections: [HubGroup] = []
    @ObservationIgnored var shownAll: Set<String> = []
    @ObservationIgnored var settingsIndex = SettingsIndex()
    public private(set) var groups: [HubGroup] = []
    public private(set) var items: [HubListItem] = []
    public private(set) var tiles: [TileGroup] = []
    public private(set) var isEmpty = true
    public internal(set) var canGoBack = false
    public internal(set) var canGoForward = false
    public private(set) var layout = HubLayout.list
    public private(set) var grouping = HubGrouping.panel
    public private(set) var tab = HubTab.spots
    public private(set) var updateCount = 0
    public private(set) var elsewhere: HubElsewhere?
    @ObservationIgnored private var kept: [HubTab: HubTabState] = [:]
    @ObservationIgnored private var folded: Set<String> = []
    @ObservationIgnored private var heldUpdates: Set<String> = []
    public private(set) var installed: [HubListItem] = []
    public private(set) var store: [HubListItem] = []
    @ObservationIgnored private var stores: [StoreShelf] = []
    @ObservationIgnored private var cards: [String: SampleCard] = [:]
    @ObservationIgnored var back: [HubStop] = []
    @ObservationIgnored var here: HubStop?
    @ObservationIgnored var forward: [HubStop] = []
    @ObservationIgnored var isPageStale = false
    @ObservationIgnored var loadedPage = HubPage.overview
    @ObservationIgnored var yours = SearchList<HubListItem>()
    @ObservationIgnored var offered = SearchList<HubListItem>()
    @ObservationIgnored private var pageGroups: [[HubListItem]] = []
    @ObservationIgnored var pageList = SearchList<HubListItem>()
    @ObservationIgnored var followsSearch = false

    public init() {}

    public var offersLayouts: Bool {
        !isSearching && tab != .settings
    }

    public var shownLayout: HubLayout {
        offersLayouts ? layout : .list
    }

    func install(_ id: String, _ isOn: Bool) {
        if isOn { installing.insert(id) } else { installing.remove(id) }
        settle()
    }

    func isInstalling(_ id: String) -> Bool {
        installing.contains(id)
    }

    public func keep(listRows next: HubListRows) {
        listRows = next
    }

    public func keep(detailsCard id: String, at rect: CGRect) {
        detailsCard = (id, rect)
    }

    public func keep(grid next: TileLayout) {
        grid = next
    }

    public func keep(gridOrigin origin: @escaping () -> CGPoint) {
        gridOrigin = origin
    }

    public func frame(inWindowOf id: String) -> CGRect? {
        rowPlaces.frame(of: id)
    }

    func row(atWindow point: CGPoint) -> String? {
        rowPlaces.id(at: point)
    }

    private var rowPlaces: RowPlaces {
        switch shownLayout {
        case .list: .outline(outline, rows: listRows)
        case .grid: isListShown ? grid.map { .tiles($0, origin: gridOrigin(), bounds: keptBounds) } ?? .hidden : .hidden
        }
    }

    public func keep(bounds rect: CGRect) {
        keptBounds = rect
    }

    @discardableResult
    func take(installed nextInstalled: [HubListItem], store nextStore: [HubListItem], pages nextPageGroups: [[HubListItem]] = [], stores nextStores: [StoreShelf] = [], cards nextCards: [String: SampleCard] = [:]) -> Bool {
        let isNewCards = nextCards != cards
        cards = nextCards
        if nextInstalled != installed || nextStore != store || nextPageGroups != pageGroups || nextStores != stores {
            stores = nextStores
            if nextInstalled != installed {
                yours = SearchList(nextInstalled, text: { Self.text(of: $0) })
                HubMeter.meter?.listBuilds += 1
                installed = nextInstalled
            }
            if nextStore != store {
                offered = SearchList(nextStore, text: { Self.text(of: $0) })
                HubMeter.meter?.listBuilds += 1
                store = nextStore
            }
            if nextPageGroups != pageGroups {
                pageList = SearchList(nextPageGroups.flatMap(\.self), text: { Self.text(of: $0) })
                HubMeter.meter?.listBuilds += 1
            }
            pageGroups = nextPageGroups
            holdUpdates()
            reshelve()
            regroup()
            takeTrail()
        } else if isNewCards {
            retile()
        }
        mark(marked.filter { id in items.contains { $0.id == id } })
        return settle()
    }

    private func go(to start: HubListStart) {
        listStart = start
        listGoes += 1
    }

    public func keep(listOffset offset: CGFloat) {
        listOffset = offset
    }

    func reopen(in next: HubSession, at home: HubTab) {
        if home != tab {
            let state = take(tab: home)
            if picked != state.picked { picked = state.picked }
        }
        session.end()
        session = next
        isPageStale = true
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
        let start = listOffset.map(HubListStart.init(kept:)) ?? .top
        go(to: start)
        settle()
    }

    @discardableResult
    func show(_ next: HubTab) -> Bool {
        guard next != tab else { return false }
        let last = leave()
        turn(to: next)
        record(from: last)
        return true
    }

    private func take(tab next: HubTab) -> HubTabState {
        kept[tab] = HubTabState(picked: picked, page: page, listOffset: listOffset, folded: folded)
        let state = kept[next] ?? HubTabState()
        tab = next
        folded = state.folded
        listOffset = state.listOffset
        return state
    }

    private func turn(to next: HubTab) {
        followsSearch = false
        let state = take(tab: next)
        reshelve()
        regroup()
        let chosen = state.picked.flatMap { id in items.contains { $0.id == id } ? id : nil } ?? firstListed
        if chosen != picked { picked = chosen }
        anchor = picked
        mark([])
        let start = state.listOffset.map(HubListStart.init(kept:)) ?? .top
        go(to: start)
        settle()
        if let picked, picked == state.picked { open(state.page) }
    }

    func open(picking id: String? = nil, in home: HubTab = .spots, fromTop: Bool = false) {
        let last = leave()
        land(on: home, picking: id, start: fromTop ? .top : id.map(HubListStart.row))
        record(from: last)
    }

    func land(on home: HubTab, picking id: String?, start: HubListStart?) {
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
        if let pickedItem { open(HubPage(of: pickedItem)) }
    }

    @discardableResult
    func open(_ next: HubPage) -> Bool {
        guard !next.isSame(as: page) else { return false }
        page = next.marking(nil)
        takePageItem()
        return true
    }

    func mark(setting item: String) {
        let next = page.marking(item)
        if next != page { page = next }
    }

    @discardableResult
    func go(to page: SettingsPage) -> Bool {
        guard picked != nil, !self.page.isSame(as: .settings(page)) else { return false }
        let last = leave()
        open(.settings(page))
        record(from: last)
        return true
    }

    @discardableResult
    func visit(_ id: String) -> Bool {
        let last = leave()
        if id == picked, marked.isEmpty, let pickedItem, open(HubPage(of: pickedItem)) {
            record(from: last)
            return true
        }
        let isShown = pick(id)
        record(from: last)
        return isShown
    }

    @discardableResult
    func pick(_ id: String) -> Bool {
        endOpening()
        if items.contains(where: { $0.id == id }) { followsSearch = false }
        guard id != picked || !marked.isEmpty, items.contains(where: { $0.id == id }) else { return false }
        anchor = id
        mark([])
        return show(id)
    }

    @discardableResult
    func toggle(_ id: String) -> Bool {
        endOpening()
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
        endOpening()
        let list = idsInSight
        guard let end = list.firstIndex(of: id) else { return false }
        let start = (anchor ?? picked).flatMap { list.firstIndex(of: $0) } ?? end
        mark(Array(list[min(start, end)...max(start, end)]))
        return show(id)
    }

    @discardableResult
    func choose(_ ids: Set<String>, isKey: Bool = false) -> Bool {
        endOpening()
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
        let list = idsInSight.filter(ids.contains)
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
    func move(by step: Int, isRepeat: Bool = false) -> Bool {
        let list = idsInSight
        guard !list.isEmpty else { return false }
        let index = picked.flatMap { list.firstIndex(of: $0) } ?? 0
        let target = min(max(index + step, 0), list.count - 1)
        guard target == index, !isRepeat else { return pick(list[target]) }
        return pick(list[step > 0 ? 0 : list.count - 1])
    }

    private var idsInSight: [String] {
        groups.filter { !$0.isFolded }.flatMap(\.items).map(\.id)
    }

    var chosenItems: [HubListItem] {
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
    func show(_ next: HubLayout) -> Bool {
        guard next != layout else { return false }
        layout = next
        return true
    }

    @discardableResult
    func show(_ next: HubGrouping) -> Bool {
        guard next != grouping else { return false }
        grouping = next
        reshelve()
        regroup()
        settle()
        return true
    }

    var firstListed: String? {
        items.first?.id
    }

    private func reshelve() {
        HubMeter.meter?.shelves += 1
        let listed: [HubGroup]
        switch tab {
        case .settings:
            listed = pageGroups.enumerated().map { HubGroup(id: "\(HubGroup.pages)/\($0.offset)", title: "", items: $0.element) }
        case .spots:
            listed = [
                HubGroup(title: "Needs You", items: installed.filter(\.needsYou), isCounted: true),
                HubGroup(updates: installed.filter { heldUpdates.contains($0.id) && !$0.needsYou }),
            ] + grouping.groups(of: installed.filter { !$0.needsYou && !heldUpdates.contains($0.id) })
        case .store:
            listed = HubShelf.groups(of: store, updates: heldUpdates, stores: stores)
        }
        sections = listed.filter { !$0.items.isEmpty || $0.state != nil }
        let updates = installed.filter(\.hasUpdate).count
        if updates != updateCount { updateCount = updates }
        let nextOverview = HubOverview(installed: installed, store: store)
        if nextOverview != overview { overview = nextOverview }
    }

    func regroup() {
        let settings = tab == .settings && isSearching ? [HubGroup(title: HubGroup.settings, items: found.settings).narrowed(to: found.settings, of: found.settingsCount)] : []
        let shown = ((isSearching ? sections.map(narrowed) : sections) + settings).filter { !$0.items.isEmpty || !isSearching && $0.state != nil }
        let next = shown.map { group in
            var group = group
            group.isFolded = !group.title.isEmpty && folded.contains(group.id)
            return group
        }
        let nextElsewhere = isSearching ? found.elsewhere(than: tab) : nil
        if nextElsewhere != elsewhere { elsewhere = nextElsewhere }
        if next != groups { groups = next }
        outline = HubOutline(groups: next, elsewhere: nextElsewhere)
        retile()
        let flat = next.flatMap(\.items)
        if flat != items { items = flat }
        let none = next.isEmpty
        if none != isEmpty { isEmpty = none }
    }

    private func retile() {
        let next = groups.map { TileGroup($0, cards: cards) }
        if next != tiles { tiles = next }
    }

    private func holdUpdates() {
        heldUpdates.formUnion((installed + store).filter(\.hasUpdate).map(\.id))
    }

    private func unfold(_ id: String?) {
        guard let id, let group = groups.first(where: { $0.isFolded && $0.items.contains { $0.id == id } }) else { return }
        fold(group.id)
    }

    func close() {
        if !proposals.isEmpty { proposals = [] }
        session.end()
    }

    @discardableResult
    func settle() -> Bool {
        let list = items
        var moved = false
        if picked != nil { isCleared = false }
        if followsSearch, !list.contains(where: { $0.id == picked }) { return false }
        let held = isSearching || item(of: page) == nil ? nil : foundRow
        if held != nil, let owner = item(of: page), list.contains(where: { $0.id == owner.id }) {
            picked = owner.id
        } else if held == nil, !list.isEmpty, !isCleared, !list.contains(where: { $0.id == picked }) {
            picked = list.first?.id
            moved = true
        }
        endJudged()
        let item = (list.first { $0.id == picked } ?? held).map(current)
        let nextPage = item.map(HubPage.init) ?? .overview
        if held == nil, nextPage != pickedItem.map(HubPage.init), nextPage != page { page = nextPage }
        if item != pickedItem {
            pickedItem = item
            isPageStale = true
        }
        takePageItem()
        let nextChosen = marked.isEmpty ? Set(picked.map { [$0] } ?? []) : Set(marked)
        if nextChosen != chosen { chosen = nextChosen }
        let nextChoice = HubChoice(chosenItems)
        if nextChoice != choice { choice = nextChoice }
        return moved
    }

    var foundRow: HubListItem? {
        guard let item = pickedItem, item.id == picked, case .setting = item.kind else { return nil }
        return item
    }

    private func current(_ item: HubListItem) -> HubListItem {
        var item = item
        if installing.contains(item.id) { item.act = .getting }
        if case .store = item.kind { item.proposal = proposals.first { $0.item == item.id } }
        return item
    }

    private func takePageItem() {
        isPageStale = isPageStale || !page.isSame(as: loadedPage)
        let next = item(of: page).map(current)
        guard next != pageItem else { return }
        pageItem = next
        isPageStale = true
    }

    private func item(of page: HubPage) -> HubListItem? {
        switch page {
        case .overview: nil
        case .settings(.top(let section), _): pageGroups.joined().first { $0.kind == .page(section) }
        case .settings(.accessOf, _): pageGroups.joined().first { $0.kind == .page(.access) }
        case .settings(.spotOf(let id), _): installed.first { $0.id == id }
        case .store(let id): store.first { $0.id == id }
        }
    }

    func lists(_ id: String?, in tab: HubTab) -> Bool {
        guard let id else { return true }
        return switch tab {
        case .spots: installed.contains { $0.id == id }
        case .store: store.contains { $0.id == id }
        case .settings: pageGroups.joined().contains { $0.id == id }
        }
    }

    private static func text(of item: HubListItem) -> SearchText {
        item.search ?? SearchText(title: item.title, subtitle: item.line)
    }
}
