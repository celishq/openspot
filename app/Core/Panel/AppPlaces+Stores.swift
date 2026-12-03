import Foundation

extension AppPlaces {
    public func foundStores(in config: Config) -> [StoreSource] {
        ([builtInStore].compactMap { $0 }.filter { $0.exists() }) + config.stores
    }

    @concurrent
    @discardableResult
    public func refreshStores(now: Date) async -> Bool {
        var changed = false
        for store in foundStores(in: config.read()) where (try? await store.github?.refresh(fetch: fetch, now: now)) == true {
            changed = true
        }
        return changed
    }

    public func readStartingSet() -> StartingSet {
        let shipped = Set(spots.coreChoices().map(SpotsFolder.coreID(of:)))
        let core = StartingSet.ids.filter(shipped.contains)
        guard let store = builtInStore, store.exists() else { return StartingSet(core: core, store: []) }
        return StartingSet(core: core, store: StartingSet.ids.filter { !spots.isCore(id: $0) && store.fetch($0) != nil })
    }

    @concurrent
    public func install(_ starting: StartingSet) async throws {
        let ids = starting.store
        guard let store = builtInStore, !ids.isEmpty else { return }
        let catalog = SpotCatalog(places: self, config: config.read(), stores: [store])
        for id in ids {
            _ = try await catalog.install(id, in: self, from: store)?.run(isConfirmed: true)
        }
        _ = try config.change { config in
            for id in ids { config.arrangement.set(isOnGrid: true, of: id) }
        }
    }
}
