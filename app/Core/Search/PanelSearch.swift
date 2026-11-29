import Foundation

struct PanelSearch: Sendable {
    private struct Kept: Sendable {
        let query: SearchQuery
        let items: [SpotItem]
        let texts: SearchIndex
        let search: ItemSearch
        let recent: [String]
        let matches: [Int]

        func matches(of next: SearchQuery, in list: ItemList) -> [Int]? {
            guard list.all == items, list.search == search, list.recent == recent, query == next || query.narrows(to: next) else { return nil }
            return matches
        }
    }

    private struct Row: Sendable {
        let list: Int
        let offset: Int
        let run: String
        let title: String
    }

    private var kept: [Kept] = []
    private var shown: (query: String, rows: [Row]) = ("", [])
    private(set) var rankedCount = 0
    private(set) var indexBuilds = 0

    mutating func matching(_ query: SearchQuery, in lists: [ItemList], groups: [Int] = [], unpickedLimit: Int = .max, limit: Int = .max) -> [(list: Int, item: SpotItem)] {
        rankedCount = 0
        let last = kept
        kept = []
        let held = shown.query.isEmpty || !query.text.hasPrefix(shown.query) ? [] : shown.rows
        let found = lists.enumerated()
            .flatMap { index, list in
                let before = last.indices.contains(index) ? last[index] : nil
                let texts = texts(of: list, before: before)
                let count = min(limit, index > 0 && list.recent.isEmpty ? unpickedLimit : .max)
                let among = before?.matches(of: query, in: list)
                let offsets = list.search == .off ? [] : among ?? Array(list.all.indices)
                rankedCount += offsets.count
                let matches = query.ranked(texts, among: offsets) { list.weights.weight(of: list.all[$0].run) }
                kept.append(Kept(query: query, items: list.all, texts: texts, search: list.search, recent: list.recent, matches: matches.map(\.offset)))
                let places = Dictionary(held.enumerated().filter { $1.list == index && list.all.indices.contains($1.offset) && list.all[$1.offset].run == $1.run && list.all[$1.offset].title == $1.title }.map { ($1.offset, $0) }, uniquingKeysWith: min)
                let staying = places.isEmpty ? [] : matches.filter { places[$0.offset] != nil }
                let room = count - staying.count
                let rest = places.isEmpty ? matches : matches.filter { places[$0.offset] == nil }
                let fresh = room > 0 ? SearchQuery.best(rest, count: room) : []
                return (staying + fresh).map { (list: index, match: $0, group: groups.indices.contains(index) ? groups[index] : 0, place: places[$0.offset] ?? .max) }
            }
            .sorted { first, second in
                let one = first.match, two = second.match
                let lead = (SearchQuery.depth(of: one.rank), first.group, first.place), next = (SearchQuery.depth(of: two.rank), second.group, second.place)
                return lead != next ? lead < next : (one.rank, -one.weight, first.list, one.offset) < (two.rank, -two.weight, second.list, two.offset)
            }
            .prefix(limit)
            .map { (list: $0.list, offset: $0.match.offset, item: lists[$0.list].all[$0.match.offset]) }
        shown = (query.text, found.map { Row(list: $0.list, offset: $0.offset, run: $0.item.run, title: $0.item.title) })
        return found.map { (list: $0.list, item: $0.item) }
    }

    private mutating func texts(of list: ItemList, before: Kept?) -> SearchIndex {
        guard list.search == .script else { return list.searchIndex }
        if let before, before.search == .script, before.items == list.all { return before.texts }
        indexBuilds += 1
        return SearchIndex(list.all.map(\.searchText))
    }
}
