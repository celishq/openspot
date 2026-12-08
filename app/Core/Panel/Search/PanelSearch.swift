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

    mutating func matching(_ query: SearchQuery, in lists: [ItemList], hiding hidden: [Set<String>] = [], unpickedLimit: Int = .max, limit: Int = .max) -> [(list: Int, item: SpotItem)] {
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
                let ranked = query.ranked(texts, among: offsets) { list.weights.weight(of: list.all[$0].run) }
                kept.append(Kept(query: query, items: list.all, texts: texts, search: list.search, recent: list.recent, matches: ranked.map(\.offset)))
                let hides = hidden.indices.contains(index) ? hidden[index] : []
                let matches = hides.isEmpty ? ranked : ranked.filter { !hides.contains(list.all[$0.offset].run) }
                let places = Dictionary(held.enumerated().filter { $1.list == index && list.all.indices.contains($1.offset) && list.all[$1.offset].run == $1.run && list.all[$1.offset].title == $1.title }.map { ($1.offset, $0) }, uniquingKeysWith: min)
                let staying = places.isEmpty ? [] : matches.filter { places[$0.offset] != nil }
                let rest = places.isEmpty ? matches : matches.filter { places[$0.offset] == nil }
                let fresh = count > 0 ? SearchQuery.best(rest, count: count) : []
                let ranks = (staying + fresh).map { SearchRank(list: index, match: $0, place: places[$0.offset]) }
                return staying.isEmpty ? ranks : Array(ranks.sorted().prefix(count))
            }
            .sorted()
            .prefix(limit)
        shown = (query.text, found.map { Row(list: $0.list, offset: $0.offset, run: lists[$0.list].all[$0.offset].run, title: lists[$0.list].all[$0.offset].title) })
        return found.map { (list: $0.list, item: lists[$0.list].all[$0.offset]) }
    }

    private mutating func texts(of list: ItemList, before: Kept?) -> SearchIndex {
        guard list.search == .script else { return list.searchIndex }
        if let before, before.search == .script, before.items == list.all { return before.texts }
        indexBuilds += 1
        return SearchIndex(list.all.map(\.searchText))
    }
}
