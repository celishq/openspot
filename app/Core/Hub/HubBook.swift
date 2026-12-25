import CoreGraphics
import Foundation
import Observation

@MainActor
@Observable
public final class HubBook {
    public let trail = HubTrail()
    public let selection = HubSelection()
    public let search = HubSearch()
    public private(set) var pickedItem: HubListItem?
    public private(set) var page = HubPage.overview
    public private(set) var pageItem: HubListItem?
    public internal(set) var proposals: [Proposal] = []
    public private(set) var overview = HubOverview()
    @ObservationIgnored private var installing: Set<String> = []
    public private(set) var session = HubSession()
    @ObservationIgnored private var listRows = HubListRows.none
    @ObservationIgnored private(set) var outline = HubOutline()
    @ObservationIgnored private(set) var detailsCard: (id: String, rect: CGRect)?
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

    public var title: String {
        search.isSearching ? "Results" : "Hub"
    }

    public var shownTitle: String {
        opening?.title ?? pageItem?.title ?? title
    }
    @ObservationIgnored private var sections: [HubGroup] = []
    public private(set) var groups: [HubGroup] = []
    public private(set) var items: [HubListItem] = []
    public private(set) var isEmpty = true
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
    @ObservationIgnored var isPageStale = false
    @ObservationIgnored var loadedPage = HubPage.overview
    @ObservationIgnored private var pageGroups: [[HubListItem]] = []

    public init() {}

    public var offersGrouping: Bool {
        !search.isSearching && tab == .spots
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

    public func frame(inWindowOf id: String) -> CGRect? {
        outline.index(of: id, in: listRows.count()).flatMap(listRows.frame)
    }

    func row(atWindow point: CGPoint) -> String? {
        listRows.index(point).flatMap { outline.id(at: $0, in: listRows.count()) }
    }

    public func keep(bounds rect: CGRect) {
        keptBounds = rect
    }

    @discardableResult
    func take(installed nextInstalled: [HubListItem], store nextStore: [HubListItem], pages nextPageGroups: [[HubListItem]] = [], stores nextStores: [StoreShelf] = []) -> Bool {
        if nextInstalled != installed || nextStore != store || nextPageGroups != pageGroups || nextStores != stores {
            stores = nextStores
            if nextInstalled != installed {
                search.take(nextInstalled, of: .spots)
                installed = nextInstalled
            }
            if nextStore != store {
                search.take(nextStore, of: .store)
                store = nextStore
            }
            if nextPageGroups != pageGroups {
                search.take(nextPageGroups.flatMap(\.self), of: .settings)
            }
            pageGroups = nextPageGroups
            holdUpdates()
            reshelve()
            regroup()
            trail.settle(where: lists)
        }
        selection.mark(selection.marked.filter { id in items.contains { $0.id == id } })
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
            selection.pick(state.picked)
        }
        session.end()
        session = next
        isPageStale = true
        search.followsFirst = false
        search.clear()
        heldUpdates = []
        holdUpdates()
        reshelve()
        regroup()
        if !wasOpen || !items.isEmpty && !items.contains(where: { $0.id == selection.picked }) { selection.pick(firstListed) }
        wasOpen = true
        selection.start(at: selection.picked)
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
        kept[tab] = HubTabState(picked: selection.picked, page: page, listOffset: listOffset, folded: folded)
        let state = kept[next] ?? HubTabState()
        tab = next
        folded = state.folded
        listOffset = state.listOffset
        return state
    }

    private func turn(to next: HubTab) {
        search.followsFirst = false
        let state = take(tab: next)
        reshelve()
        regroup()
        let chosen = state.picked.flatMap { id in items.contains { $0.id == id } ? id : nil } ?? firstListed
        selection.start(at: chosen)
        let start = state.listOffset.map(HubListStart.init(kept:)) ?? .top
        go(to: start)
        settle()
        if let picked = selection.picked, picked == state.picked { open(state.page) }
    }

    func open(picking id: String? = nil, in home: HubTab = .spots, fromTop: Bool = false) {
        let last = leave()
        land(on: home, picking: id, start: fromTop ? .top : id.map(HubListStart.row))
        record(from: last)
    }

    func land(on home: HubTab, picking id: String?, start: HubListStart?) {
        search.followsFirst = false
        if home != tab { turn(to: home) }
        search.clear()
        regroup()
        unfold(id)
        selection.start(at: id ?? firstListed)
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
        guard selection.picked != nil, !self.page.isSame(as: .settings(page)) else { return false }
        let last = leave()
        open(.settings(page))
        record(from: last)
        return true
    }

    @discardableResult
    func visit(_ id: String) -> Bool {
        let last = leave()
        if id == selection.picked, selection.marked.isEmpty, let pickedItem, open(HubPage(of: pickedItem)) {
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
        if items.contains(where: { $0.id == id }) { search.followsFirst = false }
        guard id != selection.picked || !selection.marked.isEmpty, items.contains(where: { $0.id == id }) else { return false }
        selection.mark([], from: id)
        return show(id)
    }

    @discardableResult
    func toggle(_ id: String) -> Bool {
        endOpening()
        guard items.contains(where: { $0.id == id }) else { return false }
        return selection.toggle(id).map { show($0) } ?? false
    }

    @discardableResult
    func extend(to id: String) -> Bool {
        endOpening()
        return selection.extend(to: id, in: idsInSight) && show(id)
    }

    @discardableResult
    func choose(_ ids: Set<String>, isKey: Bool = false) -> Bool {
        endOpening()
        if ids.isEmpty {
            guard selection.picked != nil || !selection.marked.isEmpty else { return false }
            search.followsFirst = false
            selection.clear()
            settle()
            return true
        }
        if !isKey, ids.count == 1, let id = ids.first { return visit(id) }
        let list = idsInSight.filter(ids.contains)
        guard let last = list.last, ids != selection.chosen else { return false }
        guard list.count > 1 else { return pick(last) }
        let next = list.first { !selection.chosen.contains($0) } ?? selection.picked.flatMap { list.contains($0) ? $0 : nil } ?? last
        selection.mark(list, from: next)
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
        let index = selection.picked.flatMap { list.firstIndex(of: $0) } ?? 0
        let target = min(max(index + step, 0), list.count - 1)
        guard target == index, !isRepeat else { return pick(list[target]) }
        return pick(list[step > 0 ? 0 : list.count - 1])
    }

    private var idsInSight: [String] {
        groups.filter { !$0.isFolded }.flatMap(\.items).map(\.id)
    }

    var chosenItems: [HubListItem] {
        selection.items(in: items)
    }

    private func show(_ id: String) -> Bool {
        search.followsFirst = false
        guard id != selection.picked else {
            settle()
            return false
        }
        selection.pick(id)
        settle()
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
        let settings = tab == .settings && search.isSearching ? [HubGroup(title: HubGroup.settings, items: search.found.settings).narrowed(to: search.found.settings, of: search.found.settingsCount)] : []
        let shown = ((search.isSearching ? sections.map { search.narrowed($0, in: tab) } : sections) + settings).filter { !$0.items.isEmpty || !search.isSearching && $0.state != nil }
        let next = shown.map { group in
            var group = group
            group.isFolded = !group.title.isEmpty && folded.contains(group.id)
            return group
        }
        let nextElsewhere = search.isSearching ? search.found.elsewhere(than: tab) : nil
        if nextElsewhere != elsewhere { elsewhere = nextElsewhere }
        if next != groups { groups = next }
        outline = HubOutline(groups: next, elsewhere: nextElsewhere)
        let flat = next.flatMap(\.items)
        if flat != items { items = flat }
        let none = next.isEmpty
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
        if !proposals.isEmpty { proposals = [] }
        session.end()
    }

    @discardableResult
    func settle() -> Bool {
        let list = items
        var moved = false
        if search.followsFirst, !list.contains(where: { $0.id == selection.picked }) { return false }
        let held = search.isSearching || item(of: page) == nil ? nil : foundRow
        if held != nil, let owner = item(of: page), list.contains(where: { $0.id == owner.id }) {
            selection.pick(owner.id)
        } else if held == nil, !list.isEmpty, !selection.isCleared, !list.contains(where: { $0.id == selection.picked }) {
            selection.pick(list.first?.id)
            moved = true
        }
        endJudged()
        let item = (list.first { $0.id == selection.picked } ?? held).map(current)
        let nextPage = item.map(HubPage.init) ?? .overview
        if held == nil, nextPage != pickedItem.map(HubPage.init), nextPage != page { page = nextPage }
        if item != pickedItem {
            pickedItem = item
            isPageStale = true
        }
        takePageItem()
        selection.settle(in: list)
        return moved
    }

    var foundRow: HubListItem? {
        guard let item = pickedItem, item.id == selection.picked, case .setting = item.kind else { return nil }
        return item
    }

    private func current(_ item: HubListItem) -> HubListItem {
        var item = item
        if installing.contains(item.id) { item.act = .getting }
        item.take(proposals.first { $0.item == item.id })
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

    private func lists(_ id: String?, in tab: HubTab) -> Bool {
        guard let id else { return true }
        return switch tab {
        case .spots: installed.contains { $0.id == id }
        case .store: store.contains { $0.id == id }
        case .settings: pageGroups.joined().contains { $0.id == id }
        }
    }

    func lists(_ stop: HubStop) -> Bool {
        lists(stop.picked, in: stop.tab)
    }
}
