import Foundation

extension SpotsModel {
    public func pick(_ id: String) {
        asOnePress {
            revealingPane {
                manage.hasListFocus = true
                guard manage.pick(id) else { return }
                showPicked()
            }
        }
    }

    public func openAccount() {
        asOnePress {
            guard arranging == .full else { return }
            manage.hasListFocus = false
            manage.open(picking: Self.accountItem)
            showPicked()
        }
    }

    public func toggleAbout() {
        asOnePress {
            guard manage.toggleAbout() else { return }
            showPicked()
        }
    }

    public func show(layout: ManageLayout) {
        asOnePress {
            guard manage.show(layout) else { return }
        }
    }

    public func show(tab: ManageTab) {
        asOnePress {
            guard manage.show(tab) else { return }
            showPicked()
        }
    }

    public func show(grouping: ManageGrouping) {
        asOnePress {
            guard manage.show(grouping) else { return }
            showPicked()
        }
    }

    public func fold(_ group: String) {
        asOnePress {
            _ = manage.fold(group)
        }
    }

    public func goBack() {
        asOnePress {
            revealingPane {
                guard manage.goBack() else { return }
                showPicked()
            }
        }
    }

    public func goForward() {
        asOnePress {
            revealingPane {
                guard manage.goForward() else { return }
                showPicked()
            }
        }
    }

    public func openItem(_ id: String) {
        asOnePress {
            manage.hasListFocus = true
            guard manage.openItem(id) else { return }
            showPicked()
        }
    }

    public func closeItem() {
        asOnePress {
            guard manage.closeItem() else { return }
            showPicked()
        }
    }

    public func toggleInspector() {
        asOnePress {
            guard arranging == .full else { return }
            manage.toggleInspector()
        }
    }

    public func getTile(_ id: String) {
        asOnePress {
            if manage.pick(id) { showPicked() }
            guard manage.picked == id, let store = arrangeStore else { return }
            Task {
                guard await store.show(id, search: nil), manage.picked == id else { return }
                getPicked()
            }
        }
    }

    public func searchManage(_ text: String) {
        asOnePress {
            let index = settingsBook.index
            guard manage.search(text, rows: { index.rows(matching: $0) }) else { return }
            searchFollow.after(.seconds(MotionTokens.searchPause)) { [weak self] in self?.followSearch() }
        }
    }

    func followSearch() {
        asOnePress {
            searchFollow.cancel()
            guard manage.followSearch() else { return }
            showPicked()
        }
    }

    public func openPage(ofSpot id: String) {
        asOnePress {
            guard hasSpot(id) else { return }
            arrange()
            guard arranging == .full else { return }
            manage.hasListFocus = false
            manage.open(picking: id)
            showPicked()
        }
    }

    public func openStorePage(_ id: String) {
        asOnePress {
            arrange()
            guard arranging == .full else { return }
            manage.open(picking: id, showsAbout: true, in: manage.store.contains { $0.id == id } ? .store : .library)
            showPicked()
        }
    }

    public func hasSpot(_ id: String) -> Bool {
        entries.contains { $0.id == id && $0.item == nil }
    }

    public func addPickedToPanel() {
        asOnePress {
            guard let item = manage.pickedItem, item.isOffPanel else { return }
            addToPanel(item.id)
        }
    }

    public func removePickedFromPanel() {
        asOnePress {
            guard let item = manage.pickedItem, item.isOnPanel else { return }
            takeOffPanel(item.id)
        }
    }

    public func updatePicked() {
        asOnePress {
            guard let item = manage.pickedItem, item.hasUpdate, let store = arrangeStore else { return }
            Task { await store.update(item.id) }
        }
    }

    public func takeOffer() {
        asOnePress {
            switch manage.pickedItem?.offer {
            case .get: getPicked()
            case .update: updatePicked()
            case .allow:
                if let id = manage.picked { fix(id) }
            case .panel(.add):
                if let id = manage.picked { addToPanel(id) }
            case .panel(.remove):
                if let id = manage.picked { takeOffPanel(id) }
            case .installing, .openInLibrary, nil: break
            }
        }
    }

    public func takeAction() {
        asOnePress {
            guard let item = manage.pickedItem else { return }
            if item.action == .openInLibrary { openPage(ofSpot: item.id) } else { takeOffer() }
        }
    }

    public func getPicked() {
        asOnePress {
            guard let item = manage.pickedItem, case .store = item.kind, !item.isInstalled, !item.isInstalling, let store = arrangeStore, store.page?.id == item.id else { return }
            manage.install(item.id)
            Task {
                await store.installPage()
                manage.install(nil)
            }
        }
    }

    public func showStore(_ id: String?, search text: String?) async -> Bool {
        arrange()
        guard let store = arrangeStore else { return false }
        guard await store.show(id, search: text) else { return false }
        guard let id else {
            openStore()
            if let text { searchManage(text) }
            return true
        }
        openStorePage(id)
        return manage.picked == id
    }

    private func openStore() {
        asOnePress {
            guard arranging == .full else { return }
            manage.open(picking: manage.store.first { !$0.isInstalled }?.id, in: .store)
            showPicked()
        }
    }

    public func showStore(source text: String) async -> Bool {
        arrange()
        guard let store = arrangeStore, await store.show(source: text), let id = store.page?.id else { return false }
        openStorePage(id)
        return manage.picked == id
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

    public func importSpots(link text: String) {
        asOnePress {
            let given = text.trimmingCharacters(in: .whitespacesAndNewlines)
            Task {
                if StoreSource.namesOneSpot(given) { _ = await showStore(source: given) } else { await addStore(given) }
            }
        }
    }

    private func addStore(_ given: String) async {
        do {
            let source = try await StoreSource.read(given, keptIn: files.config.keptStores, fetch: files.fetch)
            let said = try await source.add(to: files.config, fetch: files.fetch, now: runs.clock.now())
            toast(ToastNote(words: said.trimmingCharacters(in: .newlines)))
            await spotsChanged()
            await arrangeStore?.read()
        } catch {
            toast(.failure(Self.reason(error)))
        }
    }

    var hasArrangePage: Bool {
        arrangeStore?.ask != nil
    }

    func closeArrangePage() {
        arrangeStore?.dismissAsk()
    }

    public func keepColumns(list: CGFloat? = nil, pane: CGFloat? = nil) {
        if let list, list > 0 { manage.keep(list: list) }
        if let pane, pane > 0 { manage.columns.pane = pane }
    }

    func readColumns() {
        guard let data = files.defaults.data(forKey: Self.columnsKey), let columns = try? JSONDecoder().decode(LibraryColumns.self, from: data) else { return }
        manage.take(columns)
    }

    public func togglePane() {
        asOnePress {
            guard arranging == .full else { return }
            manage.showPane(!manage.isPaneShown)
            if !manage.isPaneShown, tip != nil { tip = nil }
            saveColumns()
        }
    }

    public func showPane(_ isShown: Bool) {
        manage.showPane(isShown)
    }

    public func showSigners(of id: String) {
        asOnePress {
            guard let page = [arrangeStore?.about, arrangeStore?.page].compactMap(\.self).first(where: { $0.id == id }), page.storeFacts.isSigned else { return }
            manage.showSigners(id)
        }
    }

    public func closeSigners() {
        asOnePress {
            manage.showSigners(nil)
        }
    }

    public var signersPage: StorePage? {
        guard let id = manage.signers else { return nil }
        return [arrangeStore?.about, arrangeStore?.page].compactMap(\.self).first { $0.id == id }
    }

    public func showList(_ isShown: Bool) {
        asOnePress {
            manage.showList(isShown)
        }
    }

    func revealingPane(_ act: () -> Void) {
        let before = paneDemo
        act()
        let after = paneDemo
        guard arranging == .full, !manage.isPaneShown, after != before, after.0 != nil || after.1 != nil || after.2 != nil else { return }
        manage.showPane(true)
    }

    private var paneDemo: (PlaceDemo?, Thing.ContentType?, Theme.Colours?) {
        (placeDemo, menuDemo?.type, previewedLook)
    }

    func saveColumns() {
        guard let data = try? JSONEncoder().encode(manage.columns) else { return }
        files.defaults.set(data, forKey: Self.columnsKey)
    }

    private static let columnsKey = "libraryColumns"

    func openManage() {
        if !settingsBook.isOpen { settingsBook.open(at: nil) }
        takeManageItems()
        manage.menuRow = nil
        manage.menuPointer = nil
        manage.reopen()
        manage.forgetTrail()
        showPicked()
    }

    func settingsLanded() {
        guard arranging == .full else { return }
        switch settingsBook.page {
        case .top(.attention): manage.open(picking: manage.installed.first(where: \.needsYou)?.id)
        case .top(let section): manage.open(picking: Self.item(of: section))
        case .accessOf: manage.open(picking: Self.item(of: .access))
        case .account: manage.open(picking: Self.accountItem)
        case .spotOf(let id): manage.open(picking: id)
        }
    }

    func takeManageItems() {
        guard arranging == .full else { return }
        let placed = Set(laidPanel().spots.map(\.id))
        let waiting = Dictionary(settingsBook.spots.waiting.map { ($0.id, $0.fix) }) { first, _ in first }
        let updates = Set(arrangeStore?.updates.map(\.id) ?? [])
        let mine = arrangeStore?.mine ?? [:]
        let yours = entries
            .filter { $0.item == nil && [.mine, .core].contains(origin(of: $0.spot)) }
            .sorted { $0.spot.comesBefore($1.spot) }
            .map { entry in
                var item = ManageItem(id: entry.id, kind: .spot(entry.spot), title: entry.spot.name, line: entry.spot.subtitle ?? entry.state.subtitle ?? "")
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
                return item
            }
        let had = Dictionary(yours.map { ($0.id, $0) }) { first, _ in first }
        let offered = (arrangeStore?.offered ?? []).map { card in
            var item = ManageItem(id: card.id, kind: .store(card.spot), title: card.spot.name, line: card.spot.subtitle ?? "")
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
            item.samples = card.samples
            return item
        }
        let settings = Self.sections.map { ManageItem(id: Self.item(of: $0), kind: .page($0), title: $0.title, line: $0.summary) }
        let wasOff = manage.pickedItem?.isOffPanel == true
        let moved = manage.take(installed: yours, store: offered, pinned: [accountItem] + settings)
        if moved { return showPicked() }
        if !wasOff, manage.pickedItem?.isOffPanel == true, selected != -1 { selected = -1 }
    }

    func showPicked() {
        defer { takePagePreview() }
        manage.meter.pageLoads += 1
        if previewedPlace?.spot != manage.picked { endPlacePreview() }
        if previewedPlace == nil { showPlace(nil) }
        guard arranging == .full else { return }
        guard let item = manage.pickedItem else { return }
        let card = placements.first { visible.indices.contains($0.index) && visible[$0.index].id == item.id }
        let next = card?.index ?? (item.isOffPanel ? -1 : selected)
        if next != selected { selected = next }
        switch item.kind {
        case .page(let section): if Self.section(of: settingsBook.page) != section { settingsBook.land(.page(.top(section))) }
        case .account: settingsBook.land(.account)
        case .row(let row): settingsBook.reveal(row)
        case .spot:
            settingsBook.land(.spotOf(item.id))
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

    private static func section(of page: SettingsPage) -> SettingsPage.Section? {
        switch page {
        case .top(let section) where section != .attention: section
        case .accessOf: .access
        default: nil
        }
    }

    private var accountItem: ManageItem {
        let account = settingsBook.account?.signedIn == true ? settingsBook.account : nil
        let handle = account?.handle.map { AccountHandle($0)?.name ?? $0 }
        return ManageItem(id: Self.accountItem, kind: .account, title: "Account", line: account == nil ? "Sign in to publish spots" : handle.map { "@\($0)" } ?? "Signed in")
    }

    private func readAbout(_ id: String) {
        guard let store = arrangeStore, store.about?.id != id else { return }
        Task { await store.showAbout(id) }
    }

    private func showAbout(_ id: String) {
        guard let store = arrangeStore, store.page?.id != id else { return }
        store.showKept(id)
        Task { _ = await store.show(id, search: nil) }
    }
}
