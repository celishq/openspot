import Foundation
import Observation

@MainActor
@Observable
public final class HubSearch {
    public private(set) var query = ""
    public private(set) var isSearching = false
    public private(set) var focus = 0
    @ObservationIgnored var followsFirst = false
    @ObservationIgnored private(set) var found = HubFound.none
    @ObservationIgnored private var shownAll: Set<HubGroup.Kind> = []
    @ObservationIgnored private var settings = SettingsIndex()
    @ObservationIgnored private var lists: [HubTab: SearchList<HubListItem>] = [:]

    func take(_ items: [HubListItem], of tab: HubTab) {
        lists[tab] = SearchList(items) { $0.search ?? SearchText(title: $0.title, subtitle: $0.line) }
        HubMeter.meter?.listBuilds += 1
    }

    func focusField() {
        focus += 1
    }

    func clear() {
        take(query: "")
        found = .none
    }

    private func take(query text: String) {
        if text != query { query = text }
        if text.isEmpty == isSearching { isSearching = !text.isEmpty }
    }

    func search(_ text: String, settings index: SettingsIndex) -> Bool {
        guard text != query else { return false }
        take(query: text)
        settings = index
        shownAll = []
        var next = HubFound.none
        if isSearching {
            let words = SearchQuery(text: text)
            HubMeter.meter?.queryFolds += 1
            next.ranks = lists.mapValues { $0.ranks(words) { $0.id } }
            findSettings(words, in: &next)
        }
        found = next
        return true
    }

    func showAll(in group: HubGroup.Kind) {
        shownAll.insert(group)
        if group == .settings { findSettings(SearchQuery(text: query), in: &found) }
    }

    func showsAll(in group: HubGroup.Kind) -> Bool {
        shownAll.contains(group)
    }

    private func findSettings(_ words: SearchQuery, in next: inout HubFound) {
        let count = shownAll.contains(.settings) ? Int.max : SpotTokens.hubSearchPicks
        let rows = settings.rows(matching: words, count: count)
        HubMeter.meter?.rowBuilds += rows.rows.count
        next.settings = rows.rows.map { HubListItem(id: $0.row.item, kind: .setting($0), title: $0.row.title, line: $0.row.name) }
        next.settingsCount = rows.total
    }

    func narrowed(_ group: HubGroup, in tab: HubTab) -> HubGroup {
        let ranks = found.ranks[tab] ?? [:]
        let matched = group.items.enumerated()
            .compactMap { offset, item in ranks[item.id].map { (tier: SearchQuery.tier(of: $0), rank: $0, offset: offset, item: item) } }
            .sorted { ($0.tier, $0.rank, $0.offset) < ($1.tier, $1.rank, $1.offset) }
        let shown = shownAll.contains(group.id) ? matched : Array(matched.prefix(SpotTokens.hubSearchPicks))
        return group.narrowed(to: shown.map(\.item), of: matched.count)
    }

    func turn(of key: ActionKey, editing: HubEditing, isFieldShown: Bool) -> HubSearchTurn? {
        guard !key.isCommand, editing != .text else { return nil }
        if key.name == "escape" { return query.isEmpty ? .close : .clear }
        if followsFirst, ["down", "up", "return"].contains(key.name) { return .follow }
        guard editing == .none, isFieldShown, key.name.count == 1, let typed = key.name.first, !typed.isWhitespace, !typed.isNewline else { return nil }
        return .focus
    }
}
