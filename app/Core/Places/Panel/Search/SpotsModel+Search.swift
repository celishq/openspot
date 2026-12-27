import Foundation

extension SpotsModel {
    public func card(id: String) -> Entry? {
        id == fieldSheet ? nil : entry(id)
    }

    nonisolated static let unpickedRows = 3

    struct SearchAsk {
        let query: SearchQuery
        let sources: [(spot: Spot?, list: ItemList, hidden: Set<String>, aliases: [String: String])]
        let search: PanelSearch
        let limit: Int
        let answers: [Entry]
        let isWhole: Bool
        let lead: Entry?
        let typed: [Entry]

        func found() -> (matches: [(list: Int, item: SpotItem)], search: PanelSearch) {
            SearchRanks.meter?.add()
            var search = search
            return (search.matching(query, in: sources.map(\.list), hiding: sources.map(\.hidden), aliases: sources.map(\.aliases), unpickedLimit: SpotsModel.unpickedRows, limit: limit), search)
        }
    }

    public func updateVisible() {
        showVisible()
    }

    func showVisible() {
        searchPane.updates += 1
        let text = trimmedQuery
        guard !text.isEmpty else {
            if searchPane.slash != nil { searchPane.slash = nil }
            searchPane.content = .cards
            return takeVisible(cards.filter(\.wantsPanel))
        }
        searchPane.index(cards)
        let command = isArranging ? nil : SlashCommand(query)
        if command != nil, searchPane.slash == nil { searchPane.indexCommands(of: cards) }
        let rows = command.map(commandEntries) ?? []
        let next = rows.isEmpty ? nil : command
        if searchPane.slash != next { searchPane.slash = next }
        searchPane.content = rows.isEmpty ? .search : .slash
        if !rows.isEmpty {
            let spots = Set(rows.map(\.spot.id))
            let previews = answers(of: answering(text) { spots.contains($0.id) })
            let previewed = Set(previews.map(\.spot.id))
            return takeVisible(previews + rows.filter { !previewed.contains($0.spot.id) })
        }
        let answering = answering(text) { isInSearch($0.id) }
        let answers = answers(of: answering).prefix(Self.searchLimit)
        let search = runs.search(of: text)
        let named = config.search.alias(named: search)?.row
        let lead = named.flatMap(found) ?? typedAlias(text)
        let ask = SearchAsk(
            query: search,
            sources: searchPane.sources.filter(\.isOn).map { (spot: $0.id == Self.spotNames.id ? nil : $0.spot, list: list(of: $0), hidden: named.map($0.runs(hiding:)) ?? $0.hiddenRuns, aliases: $0.aliases) },
            search: searchPane.matches,
            limit: max(Self.searchLimit - answers.count - (lead == nil ? 0 : 1), 0),
            answers: Array(answers),
            isWhole: !answering.contains { runsByID[$0.id]?.isAnswering == true },
            lead: lead,
            typed: typedNames(text)
        )
        takeFound(ask)
    }

    private func answering(_ text: String, among isAsked: (Entry) -> Bool) -> [Entry] {
        entries.filter { isAsked($0) && $0.spot.triggers.search }
    }

    private func answers(of answering: [Entry]) -> [Entry] {
        var ids = Set<String>()
        return answering
            .flatMap { entry in (runsByID[entry.id]?.answers ?? []).map { Entry(spot: entry.spot, item: $0, role: .answer) } }
            .filter { ids.insert($0.id).inserted }
    }

    private func placed(_ answers: [Entry], around found: [Entry]) -> [Entry] {
        answers.filter { !searchPane.answersBelow.contains($0.spot.id) } + found + searchOrder.filter(searchPane.answersBelow.contains).flatMap { id in answers.filter { $0.spot.id == id } }
    }

    private func takeFound(_ ask: SearchAsk) {
        let found = ask.found()
        searchPane.matches = found.search
        let ids = Set(ask.answers.map(\.id))
        let spots = Dictionary(cards.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let foundSpots = [ask.lead].compactMap { $0 } + found.matches.compactMap { match in
            ask.sources[match.list].spot.map { Entry(spot: $0, item: match.item) } ?? spots[match.item.run]
        }
        let named = Set(foundSpots.filter { $0.item == nil }.map(\.spot.id))
        let answers = ask.answers.filter { !searchPane.answersBelow.contains($0.spot.id) || !named.contains($0.spot.id) }
        let shown = ids.union(foundSpots.map(\.id))
        let typed = ask.typed.filter { !shown.contains($0.id) }.prefix(max(Self.searchLimit - shown.count, 0))
        let withText = Dictionary(ask.typed.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let rows = placed(answers, around: foundSpots.filter { !ids.contains($0.id) }.map { withText[$0.id] ?? $0 } + typed)
        let next = [ask.lead].compactMap { $0 } + rows.filter { $0.id != ask.lead?.id }
        if next.isEmpty, !ask.isWhole, !visible.isEmpty {
            searchPane.holdsRows = true
            return
        }
        takeVisible(next)
        Set(foundSpots.compactMap { $0.item == nil ? nil : $0.spot.id }).forEach(runs.want)
        if !isArranging { searchPane.missed.landed(query, found: visible.contains { !searchPane.answersBelow.contains($0.spot.id) }) }
    }

    func searchSize(of entry: Entry) -> SpotSize {
        if entry.role == .answer, entry.size != .strip { return entry.size }
        return entry.item == nil && entry.size.rows == 2 ? SpotSize(columns: panel.columns, rows: 2) : panel.row
    }

    func mayMove(_ id: String) -> Bool {
        guard let entry = entry(id) else { return false }
        guard !trimmedQuery.isEmpty else {
            return entry.wantsPanel != (visible.contains { $0.id == id } || leftOut.contains(id) || entry.wantsPanel && isHidden(entry))
        }
        return entry.isFound || entry.spot.joinsSearch
    }

    func searchRowsChanged() {
        guard !trimmedQuery.isEmpty, searchPane.content != .cards else { return }
        showVisible()
    }

    func noteMiss() {
        guard let search = searchPane.missed.take() else { return }
        runs.usage.missed(search, at: runs.clock.now())
    }

    func takeQuery(_ text: String) {
        attachments.hide(for: text)
        query = text
    }

    func askAnswers() {
        runs.raise(.query(query))
    }

    static func foundItem(_ card: Entry) -> SpotItem {
        SpotItem(title: card.state.title, subtitle: [card.state.subtitle, card.spot.name].compactMap { $0 }.joined(separator: " "), run: card.id, keywords: card.spot.keywords)
    }

    var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public var searchText: String {
        form?.draft.choices?.query ?? openSheet?.query ?? query
    }

    public var searchLink: String? {
        Clipboard.link(in: searchText)
    }

    public func search(_ text: String) {
        asOnePress {
            if form?.draft.choices != nil {
                form?.draft.search(text)
            } else if let file = SpotPackage.file(in: text) {
                takeQuery("")
                openSheet?.search("")
                DispatchQueue.main.async { self.openInStore([file]) }
            } else if let openSheet {
                openSheet.search(text)
            } else {
                takeQuery(text)
            }
        }
    }
}
