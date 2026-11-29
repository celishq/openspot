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
}
