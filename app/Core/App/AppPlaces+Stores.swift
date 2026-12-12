import Foundation

extension AppPlaces {
    public func relayStore(in config: Config) -> RelayStore {
        RelayStore.standard(environment: environment, config: config, keptIn: self.config.keptStores)
    }

    public func foundStores(in config: Config) -> [StoreSource] {
        let relay = relayStore(in: config)
        let relays = network != nil || relay.holdsCopy() ? [StoreSource.relay(relay)] : []
        return relays + config.stores
    }

    @concurrent
    @discardableResult
    public func refreshStores(now: Date, force: Bool = false) async -> StoreRefresh {
        var changed = false
        let found = foundStores(in: config.read())
        var failure: StoreFault?
        for store in found.compactMap(\.relay) {
            do {
                guard let network else { throw StoreFault.noNetwork }
                if try await store.refresh(network: network, now: now, force: force) { changed = true }
            } catch {
                failure = StoreFault(error)
            }
        }
        return StoreRefresh(changed: changed, failure: failure)
    }

    @concurrent
    public func getStoreSpot(_ id: String) async throws {
        let config = config.read()
        let store = relayStore(in: config)
        guard let folder = StoreSource.relay(store).find(id) else { return }
        guard let network else { throw StoreFault.noNetwork }
        let proofs = proofs
        try await store.get(folder.lastPathComponent, network: network) { proofs.readBlob($0) }
    }

    public func readStartingSet() -> StartingSet {
        let shipped = Set(spots.coreChoices().map(SpotsFolder.coreID(of:)))
        return StartingSet(core: StartingSet.ids.filter(shipped.contains))
    }
}
