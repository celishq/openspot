import Foundation

public struct SearchList<Element> {
    public let all: [Element]
    private let index: SearchIndex
    private let meanings: [SearchMeaning]

    public init(_ elements: [Element] = [], text: (Element) -> SearchText = { _ in SearchText(title: "") }) {
        all = elements
        let texts = elements.map(text)
        index = SearchIndex(texts)
        meanings = texts.contains { !$0.about.isEmpty } ? texts.map { SearchMeaning([$0.title, $0.subtitle ?? ""] + $0.keywords + $0.about) } : []
    }

    public func matching(_ query: SearchQuery) -> [Element] {
        let named = query.ranking(index, among: Array(all.indices)) { _ in 0 }
        let asked = SearchMeaning.words(in: query.text)
        guard !meanings.isEmpty, !asked.isEmpty else { return named.map { all[$0] } }
        let shown = Set(named)
        let meant = meanings.enumerated().compactMap { offset, meaning -> (offset: Int, share: Double)? in
            guard !shown.contains(offset) else { return nil }
            let share = meaning.share(of: asked)
            return share >= 0.5 ? (offset, share) : nil
        }
        return (named + meant.sorted { ($1.share, $0.offset) < ($0.share, $1.offset) }.map(\.offset)).map { all[$0] }
    }
}

extension SearchList {
    func ranks(_ query: SearchQuery, id: (Element) -> String) -> [String: Int] {
        Dictionary(query.ranked(index, among: Array(all.indices)) { _ in 0 }.map { (id(all[$0.offset]), $0.rank) }, uniquingKeysWith: min)
    }

    func best(_ query: SearchQuery, count: Int) -> (elements: [Element], total: Int) {
        let ranked = query.ranked(index, among: Array(all.indices)) { _ in 0 }
        let kept = count < ranked.count ? SearchQuery.best(ranked, count: count) : ranked.sorted()
        return (kept.map { all[$0.offset] }, ranked.count)
    }
}

extension SearchList: Sendable where Element: Sendable {}

extension SearchList: Equatable where Element: Equatable {}
