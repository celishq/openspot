import Foundation

extension SpotsModel {
    func showSettingsPage() {
        asOnePress {
            arrange()
            guard arranging == .full else { return }
            if !isSettingsShown { isSettingsShown = true }
        }
    }

    public func closeSettings() {
        asOnePress {
            guard isSettingsShown else { return }
            isSettingsShown = false
            if spotPage == nil { settingsBook.closed() }
        }
    }

    public func openPage(ofSpot id: String) {
        asOnePress {
            guard hasSpot(id) else { return }
            arrange()
            guard arranging == .full else { return }
            settingsBook.open(at: .page(.spotOf(id)))
            spotPage = SpotPage(id: id, tab: .settings)
            if let store = arrangeStore { Task { await store.open(id, isModal: true) } }
        }
    }

    public func openStorePage(_ id: String) {
        asOnePress {
            arrange()
            guard arranging == .full, let store = arrangeStore else { return }
            if hasSpot(id) { settingsBook.open(at: .page(.spotOf(id))) }
            spotPage = SpotPage(id: id, tab: .about)
            Task { await store.open(id, isModal: true) }
        }
    }

    public func show(tab: SpotPage.Tab) {
        asOnePress {
            guard var page = spotPage, page.tab != tab, tab == .about || hasSpot(page.id) else { return }
            page.tab = tab
            spotPage = page
        }
    }

    public func hasSpot(_ id: String) -> Bool {
        entries.contains { $0.id == id && $0.item == nil }
    }

    public func closeSpotPage() {
        asOnePress {
            guard spotPage != nil else { return }
            spotPage = nil
            if let store = arrangeStore, store.isModal { store.closeModal() }
            if !isSettingsShown { settingsBook.closed() }
        }
    }

    public func showInStore(_ id: String) {
        asOnePress {
            closeSettings()
            Task { _ = await showStore(id, search: nil) }
        }
    }

    public func showStore(_ id: String?, search text: String?) async -> Bool {
        arrange()
        guard let store = arrangeStore else { return false }
        if let text { searchShelf(text) }
        guard await store.show(id, search: text) else { return false }
        guard let id else { return true }
        await store.open(id, isModal: true)
        return store.isModal && store.page?.id == id
    }

    public func showStore(source text: String) async -> Bool {
        arrange()
        guard let store = arrangeStore, await store.show(source: text), let id = store.page?.id else { return false }
        await store.open(id, isModal: true)
        return store.isModal
    }

    public func closeStorePage() {
        asOnePress {
            guard let store = arrangeStore else { return }
            if store.ask != nil { return store.dismissAsk() }
            store.closeModal()
            if let home = store.sources.first(where: \.isBuiltIn), store.place != .source(home) { store.choose(.source(home)) }
        }
    }

    var hasArrangePage: Bool {
        isSettingsShown || spotPage != nil || arrangeStore.map { $0.isModal || $0.ask != nil } == true
    }

    func closeAll() {
        if arrangeStore?.ask != nil { closeStorePage() }
        closeSpotPage()
        if let store = arrangeStore, store.isModal { closeStorePage() }
        closeSettings()
    }

    func closeArrangePage() {
        if arrangeStore?.ask != nil { return closeStorePage() }
        if spotPage != nil { return closeSpotPage() }
        if let store = arrangeStore, store.isModal { return closeStorePage() }
        closeSettings()
    }
}
