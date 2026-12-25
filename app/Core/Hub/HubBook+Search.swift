import Foundation

extension HubBook {
    public func searchTurn(of key: ActionKey, editing: HubEditing) -> HubSearchTurn? {
        guard !key.isCommand, editing != .text else { return nil }
        if key.name == "escape" { return query.isEmpty ? .close : .clear }
        if followsSearch, ["down", "up", "return"].contains(key.name) { return .follow }
        guard editing == .none, isListShown, key.name.count == 1, let typed = key.name.first, !typed.isWhitespace, !typed.isNewline else { return nil }
        return .focus
    }

    func focusSearch() {
        searchFocus += 1
    }

    func narrowed(_ group: HubGroup) -> HubGroup {
        let ranks = found.ranks(in: tab)
        let matched = group.items.enumerated()
            .compactMap { offset, item in ranks[item.id].map { (tier: SearchQuery.tier(of: $0), rank: $0, offset: offset, item: item) } }
            .sorted { ($0.tier, $0.rank, $0.offset) < ($1.tier, $1.rank, $1.offset) }
        let shown = shownAll.contains(group.id) ? matched : Array(matched.prefix(SpotTokens.hubSearchPicks))
        return group.narrowed(to: shown.map(\.item), of: matched.count)
    }

    @discardableResult
    func search(_ text: String, settings index: SettingsIndex) -> Bool {
        guard text != query else { return false }
        take(query: text)
        settingsIndex = index
        shownAll = []
        var next = HubFound.none
        if isSearching {
            let words = SearchQuery(text: text)
            HubMeter.meter?.queryFolds += 1
            next.yours = yours.ranks(words) { $0.id }
            next.store = offered.ranks(words) { $0.id }
            next.pages = pageList.ranks(words) { $0.id }
            findSettings(words, in: &next)
        }
        found = next
        regroup()
        followsSearch = isSearching
        if !isSearching { settle() }
        return true
    }

    func take(query text: String) {
        if text != query { query = text }
        if text.isEmpty == isSearching { isSearching = !text.isEmpty }
        retitle()
    }

    private func retitle() {
        let next = isSearching ? "Results" : "Hub"
        if next != title { title = next }
    }

    @discardableResult
    func showAll(in group: String) -> Bool {
        guard isSearching, !shownAll.contains(group), groups.contains(where: { $0.id == group && $0.more > 0 }) else { return false }
        shownAll.insert(group)
        if group == HubGroup.settings { findSettings(SearchQuery(text: query), in: &found) }
        regroup()
        return true
    }

    private func findSettings(_ words: SearchQuery, in next: inout HubFound) {
        let count = shownAll.contains(HubGroup.settings) ? Int.max : SpotTokens.hubSearchPicks
        let rows = settingsIndex.rows(matching: words, count: count)
        HubMeter.meter?.rowBuilds += rows.rows.count
        next.settings = rows.rows.map { HubListItem(id: $0.row.item, kind: .setting($0), title: $0.row.title, line: $0.row.name) }
        next.settingsCount = rows.total
    }

    @discardableResult
    func followSearch() -> Bool {
        guard followsSearch else { return false }
        followsSearch = false
        let first = firstListed
        guard first != picked else { return false }
        picked = first
        settle()
        return true
    }
}
