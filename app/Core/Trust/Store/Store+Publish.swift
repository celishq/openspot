import Foundation

extension Store {
    func readPublished(by account: Account) async {
        guard let network = places.network else { return }
        let moderation = StoreModeration(store: places.defaultStore(in: places.config.read()), network: network, account: account)
        guard case .success(let next) = await Self.run({ try await moderation.published() }), next != published else { return }
        published = next
        listed()
    }

    func publish(_ id: String, by account: Account) async -> String? {
        guard running.insert(id).inserted else { return nil }
        listed()
        let places = places
        let result = await Self.run { try await Publication(places: places, account: account).publish(id, to: places.defaultStore(in: places.config.read())) }
        await read()
        await readPublished(by: account)
        running.remove(id)
        listed()
        switch result {
        case .success(let said):
            return said.trimmingCharacters(in: .newlines)
        case .failure(let error):
            toast(.failure("Openspot didn't publish it. \(SpotsModel.reason(error))"))
            return nil
        }
    }
}
