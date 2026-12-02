import Foundation

struct StoreShelf: Sendable {
    private let list: SearchList<StoreCard>
    private let intents: [SpotIntent]

    init(_ cards: [StoreCard]) {
        list = SearchList(cards) { SearchText(title: $0.spot.name, subtitle: $0.spot.subtitle, keywords: $0.spot.keywords) }
        intents = cards.map { SpotIntent(Self.texts(of: $0.spot)) }
    }

    var all: [StoreCard] {
        list.all
    }

    func matching(_ query: SearchQuery) -> [StoreCard] {
        let named = list.matching(query)
        let asked = SpotIntent.words(in: query.text)
        guard !asked.isEmpty else { return named }
        let shown = Set(named.map(\.id))
        let meant = zip(list.all, intents).enumerated().compactMap { offset, pair -> (card: StoreCard, share: Double, offset: Int)? in
            guard !shown.contains(pair.0.id) else { return nil }
            let share = pair.1.share(of: asked)
            return share >= 0.5 ? (pair.0, share, offset) : nil
        }
        return named + meant.sorted { ($1.share, $0.offset) < ($0.share, $1.offset) }.map(\.card)
    }

    private static func texts(of spot: Spot) -> [String] {
        let readme = Readme.read(at: Readme.url(beside: spot.url)).components(separatedBy: "\n\n").first { !$0.hasPrefix("#") } ?? ""
        return [spot.name, spot.subtitle ?? "", readme] + spot.keywords + spot.commands.compactMap(\.title) + spot.offeredActions.map(\.action.title)
            + spot.settings.map(\.title)
    }
}
