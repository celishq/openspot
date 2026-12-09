import Foundation

extension SpotsModel {
    public func pick(_ id: String) {
        choose([id])
    }

    public func show(layout: LibraryLayout) {
        asOnePress {
            guard library.show(layout) else { return }
        }
    }

    public func show(tab: LibraryTab) {
        asOnePress {
            guard library.show(tab) else { return }
            showPicked()
        }
    }

    public func show(grouping: LibraryGrouping) {
        asOnePress {
            guard library.show(grouping) else { return }
            showPicked()
        }
    }

    public func fold(_ group: String) {
        asOnePress {
            _ = library.fold(group)
        }
    }

    public func goBack() {
        asOnePress {
            revealingPane {
                guard library.goBack() else { return }
                showPicked()
            }
        }
    }

    public func goForward() {
        asOnePress {
            revealingPane {
                guard library.goForward() else { return }
                showPicked()
            }
        }
    }

    public func get(_ id: String, at cell: PanelCell? = nil) {
        asOnePress {
            if library.pick(id) { showPicked() }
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
            guard library.followSearch() else { return }
            showPicked()
        }
    }

    public func openPage(ofSpot id: String) {
        asOnePress {
            guard hasSpot(id) else { return }
            arrange()
            guard arranging == .library else { return }
            library.session.hasListFocus = false
            library.open(picking: id)
            showPicked()
        }
    }

    public func openStorePage(_ id: String) {
        asOnePress {
            arrange()
            guard arranging == .library else { return }
            library.open(picking: id, in: library.store.contains { $0.id == id } ? .store : .library)
            showPicked()
        }
    }

    public func hasSpot(_ id: String) -> Bool {
        entries.contains { $0.id == id && $0.item == nil }
    }

    public func setOnPanel(_ isOn: Bool, of ids: [String]? = nil) {
        asOnePress {
            let items = ids.map { ids in ids.compactMap { id in library.items.first { $0.id == id } } } ?? library.chosenItems
            for item in items {
                if isOn, item.isOffPanel { addToPanel(item.id) } else if !isOn, item.isOnPanel { takeOffPanel(item.id) }
            }
        }
    }

    public func takeOffer() {
        asOnePress {
            guard let item = library.pickedItem else { return }
            switch item.offer {
            case .get: getPicked()
            case .update:
                guard let store = libraryStore else { return }
                Task { await store.update(item.id) }
            case .allow: fix(item.id)
            case .panel(let act): setOnPanel(act == .add, of: [item.id])
            case .installing, .openInLibrary, nil: break
            }
        }
    }

    public func takeAction() {
        asOnePress {
            guard let item = library.pickedItem else { return }
            if item.action == .openInLibrary { openPage(ofSpot: item.id) } else { takeOffer() }
        }
    }

    public func getPicked(at cell: PanelCell? = nil) {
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
        arrange()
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
            guard arranging == .library else { return }
            library.open(picking: library.store.first { !$0.isInstalled }?.id, in: .store)
            showPicked()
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

    var hasLibraryPage: Bool {
        libraryStore?.ask != nil
    }

    func closeLibraryPage() {
        libraryStore?.dismissAsk()
    }

    public func keepColumns(list: CGFloat? = nil, pane: CGFloat? = nil) {
        if let list { library.keep(list: list) }
        if let pane, !libraryDock.isMoving { placingLibrary { library.keep(pane: pane) } }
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
            guard arranging == .library, isShown != library.isPaneShown else { return }
            var motion = 0
            change(.move, {
                motion = library.showPane(isShown)
                if !isShown { hidePanel() }
            }, completion: { [library] in library.settlePane(motion) })
            if isShown { dockPanel() }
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

    func openLibrary() {
        if !settingsBook.isOpen { settingsBook.open(at: nil) }
        takeLibraryItems()
        library.reopen(in: LibrarySession(clock: runs.clock))
        library.forgetTrail()
        showPicked()
    }

    func settingsLanded() {
        asOnePress {
            guard arranging == .library else { return }
            let page = settingsBook.page
            switch page {
            case .top(.attention): library.open(picking: library.installed.first(where: \.needsYou)?.id)
            case .top(let section): library.open(picking: Self.item(of: section))
            case .accessOf:
                library.open(picking: Self.item(of: .access))
                library.go(to: page)
            case .account: library.open(picking: Self.accountItem)
            case .spotOf(let id): library.open(picking: id)
            }
            showPicked()
        }
    }

    public func openSettingsPage(_ page: SettingsPage) {
        asOnePress {
            guard arranging == .library else { return settingsBook.go(page) }
            switch page {
            case .top(let section): library.open(picking: Self.item(of: section))
            case .account: library.open(picking: Self.accountItem)
            case .spotOf(let id): library.open(picking: id)
            case .accessOf: guard library.go(to: page) else { return }
            }
            showPicked()
        }
    }

    func takeLibraryItems() {
        guard arranging == .library else { return }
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
                item.isOnPanel = placed.contains(entry.id)
                item.isOffPanel = arranges(entry) && !item.isOnPanel
                item.hasUpdate = updates.contains(entry.id)
                item.canRemove = canRemove(entry.id)
                item.fix = waiting[entry.id] ?? nil
                item.search = Self.foundItem(entry).searchText
                return item
            }
        let had = Dictionary(yours.map { ($0.id, $0) }) { first, _ in first }
        let offered = (libraryStore?.offered ?? []).map { card in
            var item = LibraryListItem(id: card.id, kind: .store(card.spot), title: card.spot.name, line: card.spot.subtitle ?? "")
            item.location = .store
            item.size = card.samples.size
            item.isInstalled = card.mark != nil
            if let mine = had[card.id] {
                item.isOnPanel = mine.isOnPanel
                item.isOffPanel = mine.isOffPanel
                item.hasUpdate = mine.hasUpdate
                item.fix = mine.fix
            }
            item.author = card.author
            item.version = card.version
            item.updated = card.updated
            item.published = card.published
            return item
        }
        let settings = Self.sections.map { LibraryListItem(id: Self.item(of: $0), kind: .page($0), title: $0.title, line: $0.summary) }
        let wasOff = library.pickedItem?.isOffPanel == true
        let moved = library.take(installed: yours, store: offered, pinned: [accountItem] + settings)
        if moved { return showPicked() }
        if !wasOff, library.pickedItem?.isOffPanel == true, selected != -1 { selected = -1 }
    }

    func showPicked() {
        defer { takePanePreview() }
        library.meter.pageLoads += 1
        guard arranging == .library else { return }
        guard let item = library.pickedItem else { return }
        let card = placements.first { visible.indices.contains($0.index) && visible[$0.index].id == item.id }
        let next = card?.index ?? (item.isOffPanel ? -1 : selected)
        if next != selected { selected = next }
        let page = library.settingsPage
        switch item.kind {
        case .page(let section): landSettings(on: page ?? .top(section))
        case .account: landSettings(on: page ?? .account)
        case .row(let row): settingsBook.reveal(row)
        case .spot:
            landSettings(on: page ?? .spotOf(item.id))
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

    private func landSettings(on page: SettingsPage) {
        if settingsBook.page != page { settingsBook.land(.page(page)) }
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
        guard let store = libraryStore, store.page?.id != id else { return }
        store.showKept(id)
        Task { _ = await store.show(id, search: nil) }
    }
}
