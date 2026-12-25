import Foundation

enum HubShelf {
    static func featured(of store: [HubListItem]) -> [HubListItem] {
        Array(store.filter { $0.offered?.isInstalled != true && $0.spot?.uses.contains(.fullAccess) != true }.prefix(SpotTokens.hubOverviewPicks))
    }

    static func groups(of store: [HubListItem], updates held: Set<String> = [], stores: [StoreShelf] = []) -> [HubGroup] {
        let own = stores.filter(\.isRelay)
        let apart = Set(own.flatMap(\.spots))
        let shelved = store.filter { !apart.contains($0.id) }
        let featured = featured(of: shelved)
        let updates = store.filter { $0.hasUpdate || held.contains($0.id) }
        let updated = Set(updates.map(\.id))
        let taken = updated.union(featured.map(\.id))
        let new = Array(shelved.filter { !taken.contains($0.id) && $0.offered?.published != nil }.sorted { $0.offered?.published ?? .distantPast > $1.offered?.published ?? .distantPast }.prefix(SpotTokens.hubNewPicks))
        let shown = taken.union(new.map(\.id))
        let rest = shelved.filter { !shown.contains($0.id) }
        let items = Dictionary(store.map { ($0.id, $0) }) { first, _ in first }
        let apartGroups = own.map { shelf in
            HubGroup(id: "store:\(shelf.id)", title: shelf.name, items: shelf.spots.filter { !updated.contains($0) }.compactMap { items[$0] }, state: shows(shelf.state) ? shelf.state : nil)
        }
        return ([
            HubGroup(updates: updates),
            HubGroup(title: "Featured", items: featured),
            HubGroup(title: "New", items: new),
            HubGroup(title: featured.isEmpty && new.isEmpty ? "All" : "More", items: rest),
        ] + apartGroups).filter { !$0.items.isEmpty || $0.state != nil }
    }

    private static func shows(_ state: StoreState) -> Bool {
        state != .ready
    }
}
