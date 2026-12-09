import Foundation

extension SpotsModel {
    func openLibraryStore() {
        guard libraryStore == nil else { return }
        let next = storeAhead ?? makeStore()
        storeAhead = nil
        libraryStore = next
        guard next.reads == 0 else { return next.openHome() }
        storeOpening = Task { [weak next] in _ = await next?.show(nil, search: nil) }
    }

    func readLibraryAhead() {
        guard arranging != .library else { return }
        settingsBook.readAhead()
        guard storeAhead == nil else { return }
        let next = makeStore()
        storeAhead = next
        storeOpening = Task { [weak next] in await next?.read() }
    }

    private func makeStore() -> Store {
        Store(
            places: files, changed: { [weak self] in await self?.spotsChanged() },
            installed: { [weak self] id, cell in
                if case .placed(let off) = self?.showInstalled(id, at: cell) { return off } else { return [] }
            },
            toast: { [weak self] in self?.toast($0) },
            listed: { [weak self] in self?.takeLibraryItems() }
        )
    }
}
