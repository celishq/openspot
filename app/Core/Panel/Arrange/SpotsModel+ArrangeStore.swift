import Foundation

extension SpotsModel {
    func openArrangeStore() {
        guard arrangeStore == nil else { return }
        let next = Store(
            places: files, changed: { [weak self] in await self?.spotsChanged() },
            installed: { [weak self] id in
                if case .placed(let off) = self?.showInstalled(id) { return off } else { return [] }
            },
            toast: { [weak self] in self?.toast($0) },
            listed: { [weak self] in self?.takeManageItems() },
            landed: { [weak self] in await self?.libraryLanded() }
        )
        arrangeStore = next
        storeOpening = Task { [weak next] in _ = await next?.show(nil, search: nil) }
    }
}
