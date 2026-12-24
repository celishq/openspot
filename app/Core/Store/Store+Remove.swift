import Foundation

extension Store {
    func act(on id: String) -> HubAct? {
        removing.contains(id) ? .removing : publishing.contains(id) ? .publishing : nil
    }

    func remove(_ id: String, reason: String, by account: Account) async {
        guard removing.insert(id).inserted else { return }
        listed()
        let (places, now) = (places, clock.now())
        let result = await Self.run { try await StoreModeration(in: places, by: account).remove(id, reason: reason) }
        if case .success = result {
            await places.refreshStores(now: now, within: 0)
            await read(checking: false)
        }
        removing.remove(id)
        listed()
        switch result {
        case .success(let said): toast(ToastNote(words: said.trimmingCharacters(in: .newlines)))
        case .failure(let error): toast(.failure("Openspot didn't remove it. \(SpotsModel.reason(error))"))
        }
    }
}
