import Foundation

extension AppPlaces {
    public func relayStore(in config: Config) -> RelayStore {
        RelayStore.standard(environment: environment, config: config, keptIn: self.config.keptStores)
    }

    public func foundStores(in config: Config) -> [StoreSource] {
        let relay = relayStore(in: config)
        let relays = network != nil || relay.holdsCopy() ? [StoreSource.relay(relay)] : []
        return ([builtInStore].compactMap { $0 }.filter { $0.exists() }) + relays + config.stores
    }

    @concurrent
    @discardableResult
    public func refreshStores(now: Date) async -> StoreRefresh {
        var changed = false
        var seen = Set<GitHubStore>()
        let found = foundStores(in: config.read())
        let stores = (found.compactMap(\.github) + installedStores()).filter { seen.insert($0).inserted }
        for store in stores where (try? await store.refresh(fetch: fetch, now: now)) == true {
            changed = true
        }
        var failure: StoreFault?
        for store in found.compactMap(\.relay) {
            do {
                guard let network else { throw StoreFault.noNetwork }
                if try await store.refresh(network: network, now: now) { changed = true }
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

    func installedStores() -> [GitHubStore] {
        ((try? lock.entries()) ?? []).compactMap { entry in
            if case .github(let store, _) = lock.origin(of: entry), store.link.isOneSpot { store } else { nil }
        }
    }

    public func readStartingSet() -> StartingSet {
        let shipped = Set(spots.coreChoices().map(SpotsFolder.coreID(of:)))
        let core = StartingSet.ids.filter(shipped.contains)
        guard let store = builtInStore, store.exists() else { return StartingSet(core: core, store: []) }
        return StartingSet(core: core, store: StartingSet.ids.filter { !spots.isCore(id: $0) && store.find($0) != nil })
    }

    @concurrent
    public func install(_ starting: StartingSet) async throws {
        let ids = starting.store
        guard let store = builtInStore, !ids.isEmpty else { return }
        let catalog = SpotCatalog(places: self, config: config.read(), stores: [store])
        for id in ids {
            _ = try await catalog.install(id, in: self, from: store)?.run(isConfirmed: true)
        }
        let defaults = readDefaultConfig().arrangement
        _ = try config.change { config in
            for id in ids { config.arrangement.set(isOnPanel: defaults.isOnPanel(of: id) ?? true, of: id) }
        }
    }
}
