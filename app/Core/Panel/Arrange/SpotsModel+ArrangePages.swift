import Foundation

extension SpotsModel {
    func showSettingsPage() {
        asOnePress {
            arrange()
            guard arranging == .full else { return }
            if !isSettingsShown { isSettingsShown = true }
            host.showSettings()
        }
    }

    public func closeSettings() {
        asOnePress {
            guard isSettingsShown else { return }
            isSettingsShown = false
            host.hideSettings()
            settingsBook.closed()
        }
    }

    public func openPage(ofSpot id: String) {
        asOnePress {
            guard entries.contains(where: { $0.id == id && $0.item == nil }) else { return }
            settingsBook.open(at: .page(.spotOf(id)))
            showSettingsPage()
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
        isSettingsShown || arrangeStore.map { $0.isModal || $0.ask != nil } == true
    }

    func closeAll() {
        if let store = arrangeStore, store.isModal || store.ask != nil { closeStorePage() }
        closeSettings()
    }

    func closeArrangePage() {
        if let store = arrangeStore, store.isModal || store.ask != nil { return closeStorePage() }
        closeSettings()
    }
}
