import Foundation

extension SpotsModel {
    public func pick(_ id: String) {
        choose([id])
    }

    public func show(layout: LibraryLayout) {
        asOnePress {
            _ = library.show(layout)
        }
    }

    public func show(tab: LibraryTab) {
        asOnePress {
            library.show(tab)
        }
    }

    public func show(grouping: LibraryGrouping) {
        asOnePress {
            library.show(grouping)
        }
    }

    public func fold(_ group: String) {
        asOnePress {
            _ = library.fold(group)
        }
    }

    public func goBack() {
        asOnePress {
            revealingPane { library.goBack() }
        }
    }

    public func goForward() {
        asOnePress {
            revealingPane { library.goForward() }
        }
    }

    public func get(_ id: String, at cell: PanelCell? = nil) {
        asOnePress {
            library.pick(id)
            guard library.picked == id, let store = libraryStore else { return }
            let session = library.session
            Task {
                guard await store.show(id, search: nil), library.session === session, library.picked == id else { return }
                getPicked(at: cell)
            }
        }
    }

    public func searchLibrary(_ text: String) {
        asOnePress {
            guard library.search(text, settings: settingsBook.index) else { return }
            guard library.isSearching else { return library.session.follow.cancel() }
            library.session.follow.after(.seconds(MotionTokens.searchPause)) { [weak self] in self?.followSearch() }
        }
    }

    public func showAll(in group: String) {
        asOnePress {
            _ = library.showAll(in: group)
        }
    }

    func followSearch() {
        asOnePress {
            library.session.follow.cancel()
            library.followSearch()
        }
    }

    public func openPage(ofSpot id: String) {
        asOnePress {
            guard hasSpot(id) else { return }
            arrange()
            guard isLibraryOpen else { return }
            library.session.hasListFocus = false
            library.open(picking: id)
        }
    }

    public func openStorePage(_ id: String) {
        asOnePress {
            arrange()
            guard isLibraryOpen else { return }
            library.open(picking: id, in: library.store.contains { $0.id == id } ? .store : .library)
        }
    }

    func hasSpot(_ id: String) -> Bool {
        entries.contains { $0.id == id && $0.item == nil }
    }

    public func setOnPanel(_ isOn: Bool, of ids: [String]? = nil) {
        asOnePress {
            let items = ids.map { ids in ids.compactMap { id in library.items.first { $0.id == id } } } ?? library.chosenItems
            for item in items {
                if isOn, item.panel == .off { addToPanel(item.id) } else if !isOn, item.panel == .on { takeOffPanel(item.id) }
            }
        }
    }

    public func takeOffer() {
        asOnePress {
            guard let item = library.pickedItem else { return }
            switch item.offer {
            case .get, .installing: getPicked()
            case .update:
                guard let store = libraryStore else { return }
                Task { await store.update(item.id) }
            case .allow: fix(item.id)
            case .openInLibrary: openPage(ofSpot: item.id)
            case nil: break
            }
        }
    }

    func getPicked(at cell: PanelCell? = nil) {
        asOnePress {
            guard let item = library.pickedItem, case .store = item.kind, !item.isInstalled, !item.isInstalling, let store = libraryStore, store.page?.id == item.id else { return }
            library.install(item.id, true)
            Task {
                await store.installPage(at: cell)
                library.install(item.id, false)
            }
        }
    }

    public func showStore(_ id: String?, search text: String?) async -> Bool {
        asOnePress {
            arrange(at: .store)
            if id == nil, text == nil { openStore() }
        }
        guard id != nil || text != nil else { return libraryStore != nil }
        guard let store = libraryStore else { return false }
        guard await store.show(id, search: text) else { return false }
        guard let id else {
            openStore()
            if let text { searchLibrary(text) }
            return true
        }
        openStorePage(id)
        return library.picked == id
    }

    private func openStore() {
        asOnePress {
            guard isLibraryOpen else { return }
            library.open(picking: library.store.first { !$0.isInstalled }?.id, in: .store, fromTop: true)
            library.show(LibraryLayout.icon)
        }
    }

    public func showStore(source text: String) async -> Bool {
        arrange()
        guard let store = libraryStore, await store.show(source: text), let id = store.page?.id else { return false }
        openStorePage(id)
        return library.picked == id
    }

    public func openNewSpot() {
        asOnePress {
            _ = open(Self.newSpot)
        }
    }

    public func importSpots(from url: URL) {
        asOnePress {
            Task {
                if url.hasDirectoryPath, url.pathExtension != SpotPackage.fileExtension { await addStore(url.path) } else { _ = await showStore(source: url.path) }
            }
        }
    }

    private func addStore(_ given: String) async {
        do {
            let source = try await StoreSource.read(given, keptIn: files.config.keptStores, fetch: files.fetch)
            let said = try await source.add(to: files.config, fetch: files.fetch, now: runs.clock.now())
            toast(ToastNote(words: said.trimmingCharacters(in: .newlines)))
            await spotsChanged()
            await libraryStore?.read()
        } catch {
            toast(.failure(Self.reason(error)))
        }
    }

    public var isStoreHeld: Bool {
        isLibraryOpen && library.tab == .store && libraryStore?.page == nil
    }

    var hasLibraryPage: Bool {
        libraryStore?.ask != nil
    }

    public func keepColumns(list: CGFloat? = nil, pane: CGFloat? = nil) {
        if let list { library.keep(list: list) }
        if let pane, !libraryDock.isMoving { library.keep(pane: pane) }
    }

    func readColumns() {
        guard let data = files.defaults.data(forKey: Self.columnsKey), let columns = try? JSONDecoder().decode(LibraryColumns.self, from: data) else { return }
        library.take(columns)
    }

    public func togglePane() {
        showPane(!library.isPaneShown)
    }

    public func showPane(_ isShown: Bool) {
        asOnePress {
            guard isLibraryOpen, isShown != library.isPaneShown else { return }
            var motion = 0
            change(.move, {
                motion = library.showPane(isShown)
                if isShown, libraryDock == .faded { libraryDock = .inLibrary }
            }, completion: { [library] in library.settlePane(motion) })
            if !isShown, libraryDock == .movingIn { settleDock() }
            if !isShown, tip != nil { tip = nil }
        }
    }

    public func showSigners(of id: String) {
        asOnePress {
            guard let page = storePage(id), page.storeFacts.isSigned else { return }
            library.session.showSigners(id)
        }
    }

    public func closeSigners() {
        asOnePress {
            library.session.showSigners(nil)
        }
    }

    public var signersPage: StorePage? {
        library.session.signers.flatMap(storePage)
    }

    private func storePage(_ id: String) -> StorePage? {
        [libraryStore?.about, libraryStore?.page].compactMap(\.self).first { $0.id == id }
    }

    public func showList(_ isShown: Bool) {
        asOnePress {
            library.showList(isShown)
        }
    }

    func saveColumns() {
        guard let data = try? JSONEncoder().encode(library.columns) else { return }
        files.defaults.set(data, forKey: Self.columnsKey)
    }

    private static let columnsKey = "libraryColumns"

    func readPlace() {
        guard let data = files.defaults.data(forKey: Self.placeKey), let kept = try? JSONDecoder().decode(LibraryPlace.self, from: data) else { return }
        library.take(kept)
    }

    func savePlace() {
        guard library.isPlaced, let data = try? JSONEncoder().encode(library.place) else { return }
        files.defaults.set(data, forKey: Self.placeKey)
    }

    private static let placeKey = "libraryPlace"

    func openLibrary(at tab: LibraryTab) {
        if !settingsBook.isOpen { settingsBook.open(at: nil) }
        takeLibraryItems()
        library.reopen(in: LibrarySession(clock: runs.clock), at: tab)
        library.forgetTrail()
    }

    func showSettings(at place: SettingsPlace) {
        asOnePress {
            guard isLibraryOpen else { return }
            switch place {
            case .page(.top(.attention)): library.open(picking: library.installed.first(where: \.needsYou)?.id)
            case .page(.top(let section)): library.open(picking: Self.item(of: section))
            case .page(.accessOf(let id)):
                library.open(picking: Self.item(of: .access))
                library.go(to: .accessOf(id))
            case .page(.account): library.open(picking: Self.accountItem)
            case .page(.spotOf(let id)): library.open(picking: id)
            case .row(let item):
                guard let row = settingsBook.rows.row(item) else { return library.open(picking: Self.item(of: .general)) }
                library.open(picking: row.spot == ReservedSetting.appSpot ? Self.item(of: row.section ?? .general) : settingsBook.spots.standing(row.spot) == nil ? Self.item(of: .general) : row.spot)
                takePick()
                settingsBook.point(at: row)
            case .search(let words): searchLibrary(words)
            }
        }
    }

    public func openSettingsPage(_ page: SettingsPage) {
        asOnePress {
            guard isLibraryOpen else { return }
            switch page {
            case .top(let section): library.open(picking: Self.item(of: section))
            case .account: library.open(picking: Self.accountItem)
            case .spotOf(let id): library.open(picking: id)
            case .accessOf: library.go(to: page)
            }
        }
    }

    func takeLibraryItems() {
        guard isLibraryOpen else { return }
        let placed = Set(laidPanel().spots.map(\.id))
        let waiting = Dictionary(settingsBook.spots.waiting.map { ($0.id, $0.fix) }) { first, _ in first }
        let updates = Set(libraryStore?.updates.map(\.id) ?? [])
        let mine = libraryStore?.mine ?? [:]
        let yours = entries
            .filter { $0.item == nil && [.mine, .core].contains(origin(of: $0.spot)) }
            .sorted { $0.spot.comesBefore($1.spot) }
            .map { entry in
                var item = LibraryListItem(id: entry.id, kind: .spot(entry.spot), title: entry.spot.name, line: entry.spot.subtitle ?? entry.state.subtitle ?? "")
                item.location = origin(of: entry.spot) == .core ? .openspot : .yours
                item.size = entry.size
                let card = mine[entry.id]
                item.author = card?.author
                item.version = card?.version
                item.updated = card?.updated
                item.isEdited = card?.mark == .edited
                item.isRunning = entry.isActive
                item.needsYou = waiting[entry.id] != nil
                item.standing = LibraryStanding(panel: placed.contains(entry.id) ? .on : arranges(entry) ? .off : .none, hasUpdate: updates.contains(entry.id), fix: waiting[entry.id] ?? nil)
                item.canRemove = canRemove(entry.id)
                item.search = Self.foundItem(entry).searchText
                return item
            }
        let had = Dictionary(yours.map { ($0.id, $0) }) { first, _ in first }
        let offered = (libraryStore?.offered ?? []).map { card in
            var item = LibraryListItem(id: card.id, kind: .store(card.spot), title: card.spot.name, line: card.spot.subtitle ?? "")
            item.location = .store
            item.size = card.samples.size
            item.isInstalled = card.mark != nil
            if let mine = had[card.id] { item.standing = mine.standing }
            item.author = card.author
            item.version = card.version
            item.updated = card.updated
            item.published = card.published
            return item
        }
        let settings = Self.sections.map { LibraryListItem(id: Self.item(of: $0), kind: .page($0), title: $0.title, line: $0.summary) }
        library.take(installed: yours, store: offered, pinned: [accountItem] + settings)
        if pressDepth == 0 { takePick() }
    }

    func takePick() {
        if library.isPickStale { showPicked() }
    }

    private func showPicked() {
        library.isPickStale = false
        defer { takePanePreview() }
        LibraryMeter.meter?.pageLoads += 1
        guard isLibraryOpen else { return }
        guard let item = library.pickedItem else { return }
        let card = placements.first { visible.indices.contains($0.index) && visible[$0.index].id == item.id }
        let next = card?.index ?? (item.panel == .off ? -1 : selected)
        if next != selected { selected = next }
        let page = library.settingsPage
        switch item.kind {
        case .page(let section): settingsBook.show(page ?? .top(section))
        case .account: settingsBook.show(page ?? .account)
        case .row(let row): settingsBook.reveal(row)
        case .spot:
            settingsBook.show(page ?? .spotOf(item.id))
            readAbout(item.id)
        case .store: showAbout(item.id)
        }
    }

    static let accountItem = "account"
    static let newSpot = "openspot/new"
    static let sections: [SettingsPage.Section] = [.general, .keyboard, .look, .access, .contextMenu]

    static func item(of section: SettingsPage.Section) -> String {
        "openspot:\(section.rawValue)"
    }

    private var accountItem: LibraryListItem {
        let account = settingsBook.account?.signedIn == true ? settingsBook.account : nil
        let handle = account?.handle.map { AccountHandle($0)?.name ?? $0 }
        return LibraryListItem(id: Self.accountItem, kind: .account, title: "Account", line: account == nil ? "Sign in to publish spots" : handle.map { "@\($0)" } ?? "Signed in")
    }

    private func readAbout(_ id: String) {
        guard let store = libraryStore, store.about?.id != id else { return }
        Task { await store.showAbout(id) }
    }

    private func showAbout(_ id: String) {
        guard let store = libraryStore, store.page?.id != id, !store.showKept(id) else { return }
        Task { _ = await store.show(id, search: nil) }
    }
}
