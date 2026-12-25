import Foundation

extension SpotsModel {
    func openHubStore() {
        guard hubStore == nil else { return }
        let next = storeAhead ?? makeStore()
        storeAhead = nil
        hubStore = next
        storeWatch?.wake()
        guard next.reads == 0 else {
            next.openHome()
            return next.check()
        }
        storeOpening = Task { [weak next] in _ = await next?.show(nil, search: nil) }
    }

    func readHubAhead() {
        guard !isHubOpen else { return }
        settingsBook.readAhead()
        guard storeAhead == nil else { return }
        let next = makeStore()
        storeAhead = next
        storeOpening = Task { [weak next] in await next?.readKept() }
    }

    func storeAct(on id: String) -> HubAct? {
        guard let store = hubStore else { return nil }
        return store.removing.contains(id) ? .removing : store.publishing.contains(id) ? .publishing : nil
    }

    public func removeFromStore(reason: String = "") {
        asOnePress {
            guard let item = hub.pageItem, item.removalRight != nil, let listing = item.listing, item.act == nil, let store = hubStore else { return }
            let account = account
            Task {
                await store.remove(item.id, listed: listing, reason: reason, by: account)
                self.storeWatch?.wake()
            }
        }
    }

    private func makeStore() -> Store {
        Store(
            places: files, clock: runs.clock, changed: { [weak self] in await self?.spotsChanged() },
            installed: { [weak self] id, cell in
                self?.showInstalled(id, at: cell) ?? .unknown
            },
            toast: { [weak self] in self?.toast($0) },
            listed: { [weak self] in self?.takeHubItems() }
        )
    }
}
