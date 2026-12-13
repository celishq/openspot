import Foundation

extension SpotsModel {
    func openHubStore() {
        guard hubStore == nil else { return }
        let next = storeAhead ?? makeStore()
        storeAhead = nil
        hubStore = next
        let account = account
        Task { [weak next] in await next?.readPublished(by: account) }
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

    private func makeStore() -> Store {
        Store(
            places: files, clock: runs.clock, changed: { [weak self] in await self?.spotsChanged() },
            installed: { [weak self] id, cell in
                if case .placed(let off) = self?.showInstalled(id, at: cell) { return off } else { return [] }
            },
            toast: { [weak self] in self?.toast($0) },
            listed: { [weak self] in self?.takeHubItems() }
        )
    }
}
