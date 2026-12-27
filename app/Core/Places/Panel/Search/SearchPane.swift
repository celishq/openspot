import Foundation
import Observation

@MainActor
@Observable
public final class SearchPane {
    public internal(set) var slash: SlashCommand?
    public internal(set) var sources: [SearchSource] = []
    public internal(set) var aliasWords: [String: String] = [:]
    public internal(set) var hiddenSources: [SearchSource] = []
    @ObservationIgnored var content = PanelContent.cards
    @ObservationIgnored var commands = CommandIndex()
    @ObservationIgnored var matches = PanelSearch()
    @ObservationIgnored var missed = MissedSearch()
    @ObservationIgnored var answersBelow: Set<String> = []
    @ObservationIgnored var holdsRows = false
    @ObservationIgnored var updates = 0
    @ObservationIgnored private(set) var spots = ItemList()
    @ObservationIgnored private(set) var builds = 0
    @ObservationIgnored private var isStale = true

    nonisolated deinit {}

    func makeStale() {
        isStale = true
    }

    func index(_ cards: [SpotsModel.Entry]) {
        guard isStale else { return }
        isStale = false
        builds += 1
        spots.replace(cards.filter(\.isFound).map(SpotsModel.foundItem))
        indexCommands(of: cards)
    }

    func indexCommands(of cards: [SpotsModel.Entry]) {
        commands = CommandIndex(cards, aliases: aliasWords)
    }

    func note(_ card: SpotsModel.Entry?, id: String) {
        guard !isStale else { return }
        let item = card.flatMap { $0.isFound ? SpotsModel.foundItem($0) : nil }
        if spots.all.first(where: { $0.run == id }) != item { isStale = true }
    }
}
