import Foundation

extension LibraryBook {
    public func searchTurn(of key: ActionKey, editing: LibraryEditing) -> LibrarySearchTurn? {
        guard !key.isCommand, editing != .text else { return nil }
        if key.name == "escape" { return query.isEmpty ? .close : .clear }
        if followsSearch, ["down", "up", "return"].contains(key.name) { return .follow }
        guard editing == .none, isListShown, key.name.count == 1, let typed = key.name.first, !typed.isWhitespace, !typed.isNewline else { return nil }
        return .focus
    }

    func focusSearch() {
        searchFocus += 1
    }

    func narrowed(_ group: LibraryGroup) -> LibraryGroup {
        let ranks = found.ranks(of: group, in: tab)
        let matched = group.items.enumerated()
            .compactMap { offset, item in ranks[item.id].map { (tier: SearchQuery.tier(of: $0), rank: $0, offset: offset, item: item) } }
            .sorted { ($0.tier, $0.rank, $0.offset) < ($1.tier, $1.rank, $1.offset) }
        let shown = shownAll.contains(group.id) ? matched : Array(matched.prefix(SpotTokens.librarySearchPicks))
        return group.narrowed(to: shown.map(\.item), of: matched.count)
    }

    @discardableResult
    func search(_ text: String, settings index: SettingsIndex) -> Bool {
        guard text != query else { return false }
        take(query: text)
        settingsIndex = index
        shownAll = []
        var next = LibraryFound.none
        if isSearching {
            let words = SearchQuery(text: text)
            LibraryMeter.meter?.queryFolds += 1
            next.yours = yours.ranks(words) { $0.id }
            next.store = offered.ranks(words) { $0.id }
            next.pinned = pins.ranks(words) { $0.id }
            findSettings(words, in: &next)
        }
        found = next
        regroup()
        followsSearch = isSearching
        return true
    }

    func take(query text: String) {
        if text != query { query = text }
        if text.isEmpty == isSearching { isSearching = !text.isEmpty }
        retitle()
    }

    private func retitle() {
        let next = isSearching ? "Results" : "Library"
        if next != title { title = next }
    }

    @discardableResult
    func showAll(in group: String) -> Bool {
        guard isSearching, !shownAll.contains(group), groups.contains(where: { $0.id == group && $0.more > 0 }) else { return false }
        shownAll.insert(group)
        if group == LibraryGroup.settings { findSettings(SearchQuery(text: query), in: &found) }
        regroup()
        return true
    }

    private func findSettings(_ words: SearchQuery, in next: inout LibraryFound) {
        let count = shownAll.contains(LibraryGroup.settings) ? Int.max : SpotTokens.librarySearchPicks
        let rows = settingsIndex.rows(matching: words, count: count)
        LibraryMeter.meter?.rowBuilds += rows.rows.count
        next.settings = rows.rows.map { LibraryListItem(id: $0.item, kind: .row($0), title: $0.title, line: $0.name) }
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
