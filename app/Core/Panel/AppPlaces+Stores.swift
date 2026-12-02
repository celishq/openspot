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

    public func startingInStore() -> [String] {
        guard let store = builtInStore, store.exists() else { return [] }
        return SpotsFolder.startingIDs.filter { !spots.isCore(id: $0) && store.fetch($0) != nil }.sorted()
    }

    @concurrent
    public func install(starting ids: [String]) async throws {
        guard let store = builtInStore else { return }
        let catalog = SpotCatalog(places: self, config: config.read(), stores: [store])
        for id in ids {
            _ = try await catalog.install(id, in: self, from: store)?.run(isConfirmed: true)
        }
        _ = try config.change { config in
            for id in ids { config.arrangement.set(isOnGrid: true, of: id) }
        }
    }
}
