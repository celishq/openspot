import Foundation

enum LibraryShelf {
    static func featured(of store: [LibraryListItem]) -> [LibraryListItem] {
        Array(store.filter { !$0.isInstalled && $0.spot?.uses.contains(.fullAccess) != true }.prefix(SpotTokens.libraryOverviewPicks))
    }

    static func groups(of store: [LibraryListItem], updates held: Set<String> = [], stores: [StoreShelf] = []) -> [LibraryGroup] {
        let own = stores.filter { !$0.isBuiltIn }
        let apart = Set(own.flatMap(\.spots))
        let shelved = store.filter { !apart.contains($0.id) }
        let featured = featured(of: shelved)
        let updates = store.filter { $0.hasUpdate || held.contains($0.id) }
        let updated = Set(updates.map(\.id))
        let taken = updated.union(featured.map(\.id))
        let new = Array(shelved.filter { !taken.contains($0.id) && $0.published != nil }.sorted { $0.published ?? .distantPast > $1.published ?? .distantPast }.prefix(SpotTokens.libraryNewPicks))
        let shown = taken.union(new.map(\.id))
        let rest = shelved.filter { !shown.contains($0.id) }
        let items = Dictionary(store.map { ($0.id, $0) }) { first, _ in first }
        let builtIn = stores.filter { $0.isBuiltIn && shows($0.state) }.map { LibraryGroup(id: "store:\($0.id)", title: $0.name, items: [], state: $0.state) }
        let apartGroups = own.map { shelf in
            LibraryGroup(id: "store:\(shelf.id)", title: shelf.name, items: shelf.spots.filter { !updated.contains($0) }.compactMap { items[$0] }, state: shows(shelf.state) ? shelf.state : nil)
        }
        return (builtIn + [
            LibraryGroup(updates: updates),
            LibraryGroup(title: "Featured", items: featured),
            LibraryGroup(title: "New", items: new),
            LibraryGroup(title: featured.isEmpty && new.isEmpty ? "All" : "More", items: rest),
        ] + apartGroups).filter { !$0.items.isEmpty || $0.state != nil }
    }

    private static func shows(_ state: StoreState) -> Bool {
        state == .loading || state.line != nil
    }
}
