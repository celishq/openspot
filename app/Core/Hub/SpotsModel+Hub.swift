import Foundation

extension SpotsModel {
    public func pick(_ id: String) {
        choose([id])
    }

    public func show(layout: HubLayout) {
        asOnePress {
            _ = hub.show(layout)
        }
    }

    public func show(tab: HubTab) {
        asOnePress {
            hub.show(tab)
        }
    }

    public func show(grouping: HubGrouping) {
        asOnePress {
            hub.show(grouping)
        }
    }

    public func fold(_ group: String) {
        asOnePress {
            _ = hub.fold(group)
        }
    }

    public func goBack() {
        asOnePress {
            revealingPane { hub.goBack() }
        }
    }

    public func goForward() {
        asOnePress {
            revealingPane { hub.goForward() }
        }
    }

    public func get(_ id: String) {
        asOnePress {
            hub.pick(id)
            guard hub.picked == id, let store = hubStore else { return }
            let session = hub.session
            Task {
                guard await store.show(id, search: nil), hub.session === session, hub.picked == id else { return }
                getPicked()
            }
        }
    }

    func install(_ id: String, at cell: PanelCell) {
        guard let store = hubStore else { return endArrival(of: id) }
        hub.install(id, true)
        Task {
            let isDone = await store.install(id, at: cell)
            hub.install(id, false)
            if isDone { endArrival(of: id) } else { sendHome(arrival: id) }
        }
    }

    public func reviewAsked() {
        asOnePress {
            guard let store = hubStore, case .install(let review)? = store.ask else { return }
            store.dismissAsk()
            openStorePage(review.id)
        }
    }

    public func searchHub(_ text: String) {
        asOnePress {
            guard hub.search(text, settings: settingsBook.index) else { return }
            guard hub.isSearching else { return hub.session.follow.cancel() }
            hub.session.follow.after(.seconds(MotionTokens.searchPause)) { [weak self] in self?.followSearch() }
        }
    }

    public func showAll(in group: String) {
        asOnePress {
            _ = hub.showAll(in: group)
        }
    }

    func followSearch() {
        asOnePress {
            hub.session.follow.cancel()
            hub.followSearch()
        }
    }

    public func openPage(ofSpot id: String) {
        asOnePress {
            guard hasSpot(id) else { return }
            openHub()
            guard isHubOpen else { return }
            hub.session.hasListFocus = false
            hub.open(picking: id)
        }
    }

    public func openStorePage(_ id: String) {
        asOnePress {
            openHub()
            guard isHubOpen else { return }
            hub.open(picking: id, in: hub.store.contains { $0.id == id } ? .store : .spots)
        }
    }

    func hasSpot(_ id: String) -> Bool {
        entries.contains { $0.id == id && $0.item == nil }
    }

    public func setOnPanel(_ isOn: Bool, of ids: [String]? = nil) {
        asOnePress {
            let items = ids.map { ids in ids.compactMap { id in hub.items.first { $0.id == id } } } ?? hub.chosenItems
            for item in items {
                if isOn, item.panel == .off { addToPanel(item.id) } else if !isOn, item.panel == .on { takeOffPanel(item.id) }
            }
        }
    }

    public func takeOffer() {
        asOnePress {
            guard let item = hub.pickedItem else { return }
            switch item.offer {
            case .get: getPicked()
            case .update:
                guard let store = hubStore else { return }
                Task { await store.update(item.id) }
            case .allow: fix(item.id)
            case .approve: approveProposal()
            case .publish:
                guard let store = hubStore, !item.isOfferRunning else { return }
                let account = account
                Task {
                    await store.publish(item.id, by: account)
                    self.storeWatch?.wake()
                }
            case .openInSpots: openPage(ofSpot: item.id)
            case .judged, nil: break
            }
        }
    }

    @discardableResult
    func getPicked() -> Bool {
        asOnePress {
            guard let item = hub.pickedItem, case .store = item.kind, !item.isInstalled, !item.isOfferRunning, let store = hubStore, store.page?.id == item.id else { return false }
            hub.install(item.id, true)
            Task {
                await store.installPage()
                hub.install(item.id, false)
            }
            return true
        }
    }

    public func showStore(_ id: String?, search text: String?) async -> Bool {
        asOnePress {
            openHub(at: .store)
            if id == nil, text == nil { openStore() }
        }
        guard id != nil || text != nil else { return hubStore != nil }
        guard let store = hubStore else { return false }
        guard await store.show(id, search: text) else { return false }
        guard let id else {
            openStore()
            if let text { searchHub(text) }
            return true
        }
        openStorePage(id)
        return hub.picked == id
    }

    private func openStore() {
        asOnePress {
            guard isHubOpen else { return }
            hub.open(picking: hub.store.first { !$0.isInstalled }?.id, in: .store, fromTop: true)
            hub.show(HubLayout.icon)
        }
    }

    public func showStore(source text: String) async -> Bool {
        let wasOpen = isHubOpen
        openHub()
        guard let store = hubStore, await store.show(source: text), let id = store.page?.id else { return false }
        return openFresh(id, wasOpen: wasOpen)
    }

    public func showStore(proposal event: String, title: String?, _ fetch: @escaping @Sendable () async throws -> StoreSource) async throws -> StoreSource? {
        let wasOpen = isHubOpen
        asOnePress {
            openHub(at: .store)
            hub.opening = HubOpening(event: event, title: title ?? "Release")
        }
        guard hubStore != nil else { return nil }
        do {
            let source = try await fetch()
            guard hub.opening?.event == event, let store = hubStore else { return source }
            guard await store.show(proposal: event, in: source), let id = store.page?.id else {
                failOpening(event, "Openspot can't open this release.")
                return nil
            }
            guard hub.opening?.event == event else { return source }
            return openFresh(id, wasOpen: wasOpen) ? source : nil
        } catch {
            failOpening(event, Self.reason(error))
            throw error
        }
    }

    private func failOpening(_ event: String, _ reason: String) {
        if hub.opening?.event == event { hub.opening?.failure = reason }
    }

    private func openFresh(_ id: String, wasOpen: Bool) -> Bool {
        openStorePage(id)
        if !wasOpen { hub.forgetTrail() }
        return hub.picked == id
    }

    public func approveProposal() {
        judgeProposal(.approved, reason: "")
    }

    public func rejectProposal(reason: String) {
        judgeProposal(.rejected, reason: reason)
    }

    private func judgeProposal(_ verdict: StoreVerdict, reason: String) {
        asOnePress {
            guard let store = hubStore, let proposal = store.proposal, !store.running.contains(proposal.item) else { return }
            let account = account
            Task { await store.judge(verdict, reason: reason, by: account) }
        }
    }

    public func openNewSpot() {
        asOnePress {
            _ = open(Self.newSpot)
        }
    }

    public func importSpots(from url: URL) {
        asOnePress {
            Task {
                _ = await showStore(source: url.path)
            }
        }
    }

    public var isStoreHeld: Bool {
        isHubOpen && hub.tab == .store && hubStore?.isSettled != true
    }

    var hasHubPage: Bool {
        hubStore?.ask != nil
    }

    public func keepColumns(list: CGFloat? = nil, pane: CGFloat? = nil) {
        if let list { hub.keep(list: list) }
        if let pane { hub.keep(pane: pane) }
    }

    func readColumns() {
        guard let data = files.defaults.data(forKey: Self.columnsKey), let columns = try? JSONDecoder().decode(HubColumns.self, from: data) else { return }
        hub.take(columns)
    }

    public func togglePane() {
        showPane(!hub.isPaneShown)
    }

    public func showPane(_ isShown: Bool) {
        asOnePress {
            guard isHubOpen, isShown != hub.isPaneShown else { return }
            var motion = 0
            change(.move, {
                motion = hub.showPane(isShown)
            }, completion: { [hub] in hub.settlePane(motion) })
            if !isShown, tip != nil { tip = nil }
        }
    }

    public func showList(_ isShown: Bool) {
        asOnePress {
            guard isShown != hub.isListShown else { return }
            change(.move) { hub.showList(isShown) }
        }
    }

    func saveColumns() {
        guard let data = try? JSONEncoder().encode(hub.keptColumns) else { return }
        files.defaults.set(data, forKey: Self.columnsKey)
    }

    private static let columnsKey = "hubColumns"


    public func keepHub(window content: CGRect) {
        hub.keep(window: content)
    }

    public func keepHubPanel(corner: CGPoint) {
        hub.keep(panelCorner: corner)
    }

    public func keepCanvas(pane: CGRect) {
        host.snap { hub.keep(canvas: pane) }
    }

    func loadHub(at tab: HubTab) {
        if !settingsBook.isOpen { settingsBook.open(at: nil) }
        takeHubItems()
        hub.reopen(in: HubSession(clock: runs.clock), at: tab)
        hub.forgetTrail()
    }

    func showSettings(at place: SettingsPlace) {
        asOnePress {
            guard isHubOpen else { return }
            let tab = hubTab(of: place)
            switch place {
            case .page(.top(.attention)): hub.open(picking: hub.installed.first(where: \.needsYou)?.id, in: tab)
            case .page(.top(let section)): hub.open(picking: Self.item(of: section), in: tab)
            case .page(.accessOf(let id)):
                hub.open(picking: Self.item(of: .access), in: tab)
                hub.go(to: .accessOf(id))
            case .page(.spotOf(let id)): hub.open(picking: id, in: tab)
            case .row(let item):
                guard let row = settingsBook.rows.row(item), let page = settingsBook.rows.page(of: row) else { return showSettings(at: .general) }
                showSettings(at: .page(page))
                takePick()
                settingsBook.point(at: row)
            case .adding(let item):
                showSettings(at: .row(item))
                if let row = settingsBook.rows.row(item) { openNewItem(of: row) }
            case .search(let words):
                hub.show(tab)
                searchHub(words)
            }
        }
    }

    func hubTab(of place: SettingsPlace) -> HubTab {
        switch place {
        case .page(.top(.attention)), .page(.spotOf): .spots
        case .row(let item), .adding(let item):
            settingsBook.rows.row(item).flatMap(settingsBook.rows.page).map { hubTab(of: .page($0)) } ?? .settings
        case .page, .search: .settings
        }
    }

    public func openSettingsPage(_ page: SettingsPage) {
        asOnePress {
            guard case .accessOf = page else { return showSettings(at: .page(page)) }
            guard isHubOpen else { return }
            hub.go(to: page)
        }
    }

    func takeHubItems() {
        guard isHubOpen else { return }
        let placed = Set(laidPanel().spots.map(\.id))
        let waiting = Dictionary(settingsBook.spots.waiting.map { ($0.id, $0.fix) }) { first, _ in first }
        let updates = Set(hubStore?.updates.map(\.id) ?? [])
        let mine = hubStore?.mine ?? [:]
        var yours = entries
            .filter { $0.item == nil && [.mine, .core].contains(origin(of: $0.spot)) }
            .sorted { $0.spot.comesBefore($1.spot) }
            .map { entry in
                var item = HubListItem(id: entry.id, kind: .spot(entry.spot), title: entry.spot.name, line: entry.spot.subtitle ?? entry.state.subtitle ?? "")
                item.location = origin(of: entry.spot) == .core ? .openspot : .yours
                item.size = entry.size
                let card = mine[entry.id]
                item.author = card?.author
                item.version = card?.version
                item.updated = card?.updated
                item.isEdited = card?.copy == .edited
                item.isRunning = entry.isActive
                if card?.ownership == .yours { item.inStore = storeWatch?.releases[entry.id].map { .released($0.version, $0.status) } ?? .notPublished }
                item.isOfferRunning = hubStore?.running.contains(entry.id) == true
                item.attention = waiting[entry.id] != nil ? .permission : card?.ownership == .yours && storeWatch?.unseen.contains(entry.id) == true ? .newVerdict : nil
                item.standing = HubStanding(panel: placed.contains(entry.id) ? .on : arranges(entry) ? .off : .none, hasUpdate: updates.contains(entry.id), fix: waiting[entry.id] ?? nil)
                item.canRemove = canRemove(entry.id)
                item.search = Self.foundItem(entry).searchText
                item.picture = settingsBook.pictures[entry.id]
                return item
            }
        let listed = Set(yours.map(\.id))
        let turnedOff = lastScan.spots
            .filter { $0.isOff && !listed.contains($0.id) && [.mine, .core].contains(origin(of: $0)) }
            .sorted { $0.comesBefore($1) }
            .map { spot in
                var item = HubListItem(id: spot.id, kind: .spot(spot), title: spot.name, line: spot.subtitle ?? "")
                item.location = origin(of: spot) == .core ? .openspot : .yours
                item.isOff = true
                item.picture = settingsBook.pictures[spot.id]
                return item
            }
        yours += turnedOff
        let had = Dictionary(yours.map { ($0.id, $0) }) { first, _ in first }
        let offered = (hubStore?.offered ?? []).map { card in
            var item = HubListItem(id: card.id, kind: .store(card.spot), title: card.spot.name, line: card.spot.subtitle ?? "")
            item.location = .store
            item.size = card.samples.size
            item.isInstalled = card.copy != .missing
            if item.isInstalled, let mine = had[card.id] { item.standing = mine.standing }
            item.author = card.author
            item.version = card.version
            item.updated = card.updated
            item.published = card.published
            item.proposal = hubStore?.proposal?.item == card.id ? hubStore?.proposal?.event : nil
            item.verdict = item.proposal == nil ? nil : hubStore?.proposal?.verdict
            item.isOfferRunning = item.proposal != nil && hubStore?.running.contains(card.id) == true
            return item
        }
        let settings = SettingsPage.Section.groups.map { $0.map(settingsItem) }
        hub.take(installed: yours, store: offered, pages: settings, stores: hubStore?.stores ?? [], cards: (hubStore?.samples ?? [:]).mapValues(\.card))
        if pressDepth == 0 { takePick() }
    }

    func takePick() {
        if hub.isPickStale { showPicked() }
    }

    private func showPicked() {
        hub.isPickStale = false
        defer { takePanePreview() }
        HubMeter.meter?.pageLoads += 1
        guard isHubOpen else { return }
        guard let item = hub.pickedItem else { return }
        let card = placements.first { visible.indices.contains($0.index) && visible[$0.index].id == item.id }
        let next = card.map { PanelSelection.card($0.index) } ?? (item.panel == .off ? .nothing : selection)
        if next != selection { selection = next }
        let page = hub.settingsPage
        switch item.kind {
        case .page(let section): settingsBook.show(page ?? .top(section))
        case .row(let row): settingsBook.reveal(row)
        case .spot:
            settingsBook.show(page ?? .spotOf(item.id))
            settingsBook.readSettingItems(of: item.id)
            readAbout(item.id)
            storeWatch?.see(item.id)
        case .store: showAbout(item.id)
        }
    }

    static let newSpot = "openspot/new"

    static func item(of section: SettingsPage.Section) -> String {
        "openspot:\(section.rawValue)"
    }

    private func settingsItem(_ section: SettingsPage.Section) -> HubListItem {
        guard section == .account else { return HubListItem(id: Self.item(of: section), kind: .page(section), title: section.title, line: section.summary) }
        let account = settingsBook.account?.signedIn == true ? settingsBook.account : nil
        let handle = account?.handle.map { AccountHandle($0)?.name ?? $0 }
        return HubListItem(id: Self.item(of: section), kind: .page(section), title: account == nil ? "Sign In" : handle.map { "@\($0)" } ?? "Signed In", line: section.summary)
    }

    public func hubRow(atWindow point: CGPoint) -> String? {
        hub.row(atWindow: point)
    }

    public func fetchStoreSpot(_ id: String) {
        guard let item = hub.items.first(where: { $0.id == id }), case .store = item.kind, !item.isInstalled, let store = hubStore else { return }
        store.fetch(id)
    }

    private func readAbout(_ id: String) {
        guard let store = hubStore, store.about?.id != id else { return }
        Task { await store.showAbout(id) }
    }

    private func showAbout(_ id: String) {
        guard let store = hubStore, store.page?.id != id, !store.showKept(id) else { return }
        Task { _ = await store.show(id, search: nil) }
    }
}
