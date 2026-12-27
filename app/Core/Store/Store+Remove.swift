import Foundation

extension Store {
    func remove(_ id: String, listed listing: SpotListing, reason: String, by account: Account) async {
        guard removing.insert(id).inserted else { return }
        listed()
        let (places, now) = (places, clock.now())
        let result = await Self.run { try await StoreModeration(in: places, by: account).remove(listing.spot, of: listing.account, reason: reason) }
        if case .success = result {
            await places.refreshStores(now: now, within: 0)
            await read(checking: false)
        }
        removing.remove(id)
        listed()
        switch result {
        case .success(let said): toast(ToastNote(words: said.trimmingCharacters(in: .newlines)))
        case .failure(let error): toast(.failure("Openspot didn't remove it. \(SpotError.reason(of: error))"))
        }
    }
}
