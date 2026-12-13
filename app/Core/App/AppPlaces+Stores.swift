import Foundation

extension AppPlaces {
    public func defaultStore(in config: Config) -> RelayStore {
        RelayStore.defaultStore(environment: environment, config: config, keptIn: self.config.keptStores)
    }

    public var proposals: URL {
        config.keptStores.deletingLastPathComponent().appendingPathComponent("proposed", isDirectory: true)
    }

    public func stores(in config: Config) -> DefaultedList<StoreAddress> {
        RelayStore.addresses(environment: environment, config: config)
    }

    public func relayStores(in config: Config) -> [RelayStore] {
        RelayStore.all(environment: environment, config: config, keptIn: self.config.keptStores)
    }

    public func foundStores(in config: Config) -> [StoreSource] {
        relayStores(in: config).filter { network != nil || $0.copy.holds() }.map(StoreSource.relay)
    }

    @concurrent
    @discardableResult
    public func refreshStores(now: Date, within limit: TimeInterval = RelayCopy.checkEvery) async -> StoreRefresh {
        let found = foundStores(in: config.read())
        var failure: StoreFault?
        for store in found.compactMap(\.relay) {
            do {
                try await relayCopies.refresh(store.copy, network: network, now: now, within: limit)
            } catch {
                failure = StoreFault(error)
            }
        }
        return StoreRefresh(failure: failure)
    }

    public func readStoreMarks() -> StoreMarks {
        let stores = relayStores(in: config.read())
        return StoreMarks(
            stamps: Dictionary(stores.compactMap { store in store.copy.read().map { (store, $0.checked) } }) { first, _ in first },
            failures: Dictionary(stores.compactMap { store in relayCopies.failure(of: store.copy).map { (store, $0) } }) { first, _ in first }
        )
    }

    @concurrent
    public func getStoreSpot(_ id: String, in chosen: RelayStore? = nil) async throws {
        let config = config.read()
        let stores = chosen.map { [$0] } ?? relayStores(in: config)
        let holding = stores.filter { StoreSource.relay($0).find(id) != nil }
        if holding.count > 1 {
            let name = StoreSource.relay(holding[0]).spots().first { $0.id == id }?.spots.first?.name ?? id
            throw SpotError.failed(1, "\(name) is in \(holding.count) stores, \(holding.map(\.name).joined(separator: " and ")), so Openspot installed nothing. To get it, open it in the Store.")
        }
        guard let store = holding.first, let folder = StoreSource.relay(store).find(id) else { return }
        guard let network else { throw StoreFault.noNetwork }
        let proofs = proofs
        try await store.copy.get(folder.lastPathComponent, network: network) { proofs.readBlob($0) }
    }

    public func readStartingSet() -> StartingSet {
        let shipped = Set(spots.coreChoices().map(SpotsFolder.coreID(of:)))
        return StartingSet(core: StartingSet.ids.filter(shipped.contains))
    }
}
