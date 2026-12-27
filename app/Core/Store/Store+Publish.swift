import Foundation

extension Store {
    func publish(_ id: String, by account: Account) async -> String? {
        guard publishing.insert(id).inserted else { return nil }
        listed()
        let places = places
        let result = await Self.run { try await Publication(places: places, account: account).publish(id, to: places.defaultStore(in: places.config.read())) }
        await read()
        publishing.remove(id)
        listed()
        switch result {
        case .success(let said):
            return said.trimmingCharacters(in: .newlines)
        case .failure(let error):
            toast(.failure("Openspot didn't publish it. \(SpotError.reason(of: error))"))
            return nil
        }
    }
}
