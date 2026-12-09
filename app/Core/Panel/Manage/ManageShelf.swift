import Foundation

enum ManageShelf {
    static func featured(of store: [ManageItem]) -> [ManageItem] {
        Array(store.filter { !$0.isInstalled && $0.spot?.uses.contains(.fullAccess) != true }.prefix(SpotTokens.manageOverviewPicks))
    }

    static func groups(of store: [ManageItem], updates held: Set<String> = []) -> [ManageGroup] {
        let featured = featured(of: store)
        let updates = store.filter { $0.hasUpdate || held.contains($0.id) }
        let taken = Set((featured + updates).map(\.id))
        let new = Array(store.filter { !taken.contains($0.id) && $0.published != nil }.sorted { $0.published ?? .distantPast > $1.published ?? .distantPast }.prefix(SpotTokens.manageNewPicks))
        let shown = taken.union(new.map(\.id))
        let rest = store.filter { !shown.contains($0.id) }
        return [
            ManageGroup(updates: updates),
            ManageGroup(title: "Featured", items: featured),
            ManageGroup(title: "New", items: new),
            ManageGroup(title: featured.isEmpty && new.isEmpty ? "All" : "More", items: rest),
        ].filter { !$0.items.isEmpty }
    }
}
