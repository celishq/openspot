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

    public func get(_ id: String) {
        asOnePress {
            hub.pick(id)
            guard hub.selection.picked == id, let store = hubStore else { return }
            let session = hub.session
            Task {
                guard await store.show(id, search: nil), hub.session === session, hub.selection.picked == id else { return }
                getPage()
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

    public func openStorePage(_ id: String) {
        asOnePress {
            openHub()
            guard isHubOpen else { return }
            hub.open(picking: id, in: hub.store.contains { $0.id == id } ? .store : .spots)
        }
    }

    @discardableResult
    func getPage() -> Bool {
        asOnePress {
            guard let item = hub.pageItem, item.offered?.isInstalled == false, item.act == nil, let store = hubStore, store.page?.id == item.id else { return false }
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
        return hub.selection.picked == id
    }

    private func openStore() {
        asOnePress {
            guard isHubOpen else { return }
            hub.open(picking: hub.store.first { $0.offered?.isInstalled == false }?.id, in: .store, fromTop: true)
        }
    }

    public func showStore(source text: String) async -> Bool {
        let wasOpen = isHubOpen
        openHub()
        guard let store = hubStore, await store.show(source: text), let id = store.page?.id else { return false }
        hub.forgetProposals()
        return openFresh(id, wasOpen: wasOpen)
    }

    func openFresh(_ id: String, wasOpen: Bool) -> Bool {
        openStorePage(id)
        if !wasOpen { hub.forgetTrail() }
        return hub.selection.picked == id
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

    var hasStoreAsk: Bool {
        hubStore?.ask != nil
    }

    public func fetchStoreSpot(_ id: String) {
        guard let item = hub.items.first(where: { $0.id == id }), item.offered?.isInstalled == false, let store = hubStore else { return }
        store.fetch(id)
    }
}
