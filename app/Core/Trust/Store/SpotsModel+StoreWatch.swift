import Foundation

extension SpotsModel {
    public func watchStore() {
        if storeWatch == nil {
            let files = files
            storeWatch = StoreWatch(
                places: files, clock: runs.clock,
                account: { [weak self] in self?.account ?? Account(store: files.account, allows: { _ in false }) },
                hears: { [weak self] in self?.runs.byID.values.contains { $0.spot.triggers.events.contains(EventName.storeRelease) } ?? false },
                raise: { [weak self] name, value in
                    self?.runs.raise(.named(name, value: value, showsEachSpot: true))
                    if name == EventName.storeVerdict { self?.takeHubItems() }
                }
            )
        }
        storeWatch?.wake()
    }
}
