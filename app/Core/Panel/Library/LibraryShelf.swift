import Foundation

enum LibraryShelf {
    static func featured(of store: [LibraryListItem]) -> [LibraryListItem] {
        Array(store.filter { !$0.isInstalled && $0.spot?.uses.contains(.fullAccess) != true }.prefix(SpotTokens.libraryOverviewPicks))
    }

    static func groups(of store: [LibraryListItem], updates held: Set<String> = []) -> [LibraryGroup] {
        let featured = featured(of: store)
        let updates = store.filter { $0.hasUpdate || held.contains($0.id) }
        let taken = Set((featured + updates).map(\.id))
        let new = Array(store.filter { !taken.contains($0.id) && $0.published != nil }.sorted { $0.published ?? .distantPast > $1.published ?? .distantPast }.prefix(SpotTokens.libraryNewPicks))
        let shown = taken.union(new.map(\.id))
        let rest = store.filter { !shown.contains($0.id) }
        return [
            LibraryGroup(updates: updates),
            LibraryGroup(title: "Featured", items: featured),
            LibraryGroup(title: "New", items: new),
            LibraryGroup(title: featured.isEmpty && new.isEmpty ? "All" : "More", items: rest),
        ].filter { !$0.items.isEmpty }
    }
}
