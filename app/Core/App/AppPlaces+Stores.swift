import Foundation

extension AppPlaces {
    public func defaultStore(in config: Config) -> RelayStore {
        RelayStore.defaultStore(environment: environment, config: config, keptIn: self.config.keptStores)
    }

    public func stores(in config: Config) -> DefaultedList<StoreAddress> {
        RelayStore.addresses(environment: environment, config: config)
    }

    public func relayStores(in config: Config) -> [RelayStore] {
        RelayStore.all(environment: environment, config: config, keptIn: self.config.keptStores)
    }

    public func foundStores(in config: Config) -> [StoreSource] {
        relayStores(in: config).filter { network != nil || $0.holdsCopy() }.map(StoreSource.relay)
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
    public func getStoreSpot(_ id: String, in chosen: RelayStore? = nil) async throws {
        let config = config.read()
        let stores = chosen.map { [$0] } ?? relayStores(in: config)
        guard let store = stores.first(where: { StoreSource.relay($0).find(id) != nil }), let folder = StoreSource.relay(store).find(id) else { return }
        guard let network else { throw StoreFault.noNetwork }
        let proofs = proofs
        try await store.get(folder.lastPathComponent, network: network) { proofs.readBlob($0) }
    }

    public func readStartingSet() -> StartingSet {
        let shipped = Set(spots.coreChoices().map(SpotsFolder.coreID(of:)))
        return StartingSet(core: StartingSet.ids.filter(shipped.contains))
    }
}
