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
        visibleUpdates += 1
        let text = trimmedQuery
        guard !text.isEmpty else {
            if slash != nil { slash = nil }
            content = .cards
            foundSpots = []
            return takeVisible(cards.filter(\.isOnPanel))
        }
        indexSpots()
        let command = isArranging ? nil : SlashCommand(query)
        if command != nil, slash == nil { commands = CommandIndex(cards, aliases: aliasWords) }
        let rows = command.map(commandEntries) ?? []
        let next = rows.isEmpty ? nil : command
        if slash != next { slash = next }
        content = rows.isEmpty ? .search : .slash
        if !rows.isEmpty {
            foundSpots = []
            let spots = Set(rows.map(\.spot.id))
            let previews = answers(of: answering(text) { spots.contains($0.id) })
            let previewed = Set(previews.map(\.spot.id))
            return takeVisible(previews + rows.filter { !previewed.contains($0.spot.id) })
        }
        let answering = answering(text) { isInSearch($0.id) }
        let answers = answers(of: answering).prefix(Self.searchLimit)
        let search = runs.search(of: text)
        let named = config.search.alias(named: search)?.row
        let lead = named.flatMap(found)
        let ask = SearchAsk(
            query: search,
            sources: searchSources.filter(\.isOn).map { (spot: $0.id == Self.spotNames.id ? nil : $0.spot, list: list(of: $0), hidden: named.map($0.runs(hiding:)) ?? $0.hiddenRuns, aliases: $0.aliases) },
            search: panelSearch,
            limit: max(Self.searchLimit - answers.count - (lead == nil ? 0 : 1), 0),
            answers: Array(answers),
            isWhole: !answering.contains { runsByID[$0.id]?.isAnswering == true },
            lead: lead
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

    func indexSpots() {
        guard spotListIsStale else { return }
        spotListIsStale = false
        spotListBuilds += 1
        spotList.replace(cards.filter(\.isFound).map(Self.foundItem))
        commands = CommandIndex(cards, aliases: aliasWords)
    }

    private func placed(_ answers: [Entry], around found: [Entry]) -> [Entry] {
        answers.filter { !answersBelow.contains($0.spot.id) } + found + searchOrder.filter(answersBelow.contains).flatMap { id in answers.filter { $0.spot.id == id } }
    }

    private func takeFound(_ ask: SearchAsk) {
        let found = ask.found()
        panelSearch = found.search
        let ids = Set(ask.answers.map(\.id))
        let spots = Dictionary(cards.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        foundSpots = [ask.lead].compactMap { $0 } + found.matches.compactMap { match in
            ask.sources[match.list].spot.map { Entry(spot: $0, item: match.item) } ?? spots[match.item.run]
        }
        let named = Set(foundSpots.filter { $0.item == nil }.map(\.spot.id))
        let answers = ask.answers.filter { !answersBelow.contains($0.spot.id) || !named.contains($0.spot.id) }
        let rows = placed(answers, around: foundSpots.filter { !ids.contains($0.id) })
        let next = [ask.lead].compactMap { $0 } + rows.filter { $0.id != ask.lead?.id }
        if next.isEmpty, !ask.isWhole, !visible.isEmpty {
            holdsRows = true
            return
        }
        takeVisible(next)
        Set(foundSpots.compactMap { $0.item == nil ? nil : $0.spot.id }).forEach(runs.want)
        if !isArranging { missedSearch.landed(query, found: visible.contains { !answersBelow.contains($0.spot.id) }) }
    }

    private func takeVisible(_ next: [Entry]) {
        holdsRows = false
        let isFixed = content.isFixed
        if isPanelFixed != isFixed { isPanelFixed = isFixed }
        let top: CGFloat = 0
        if isFixed, let placed = gesture?.placed {
            let shown = Set(visible.map(\.id))
            let isWhole = drag?.isGuest != true || next.allSatisfy { shown.contains($0.id) || leftOut.contains($0.id) }
            if isWhole, placed.panel == panel, next.filter({ shown.contains($0.id) }) == visible {
                lay(placed.layout, top: top)
                return
            }
            if drag?.isGuest != true { dropGesture() }
        }
        let placedAll = isFixed
            ? panel.place(next.map { PanelSpot(size: $0.homeSize, cell: $0.cell(in: panel)) })
            : panel.list(next.map(searchSize))
        let empty = isFixed ? Set(placedAll.map(\.index).filter { hasEmptyShape(next[$0]) }) : []
        let isOpened = isFixed && !isArranging
        homePlacements = isOpened ? placedAll : nil
        let grown = placedAll.filter { !empty.contains($0.index) }.map { ($0.index, next[$0.index].size.rows) }
        let opened = isOpened ? panel.opening(placedAll, rows: Dictionary(uniqueKeysWithValues: grown)) : placedAll
        let laid = empty.isEmpty ? opened : panel.closing(opened, dropping: empty)
        let shown = laid.map { next[$0.index] }
        if shown != visible { visible = shown }
        if isFixed {
            let placed = Set(placedAll.map { next[$0.index].id })
            let left = Set(next.map(\.id)).subtracting(placed)
            if left != leftOut { leftOut = left }
            runs.take(panel: placed)
            countOffPanelSpots(placed: placed)
        }
        let placed = withArrivals(laid.enumerated().map { $0.element.reindexed($0.offset) })
        guard isFixed, let moved = drag?.among(placed) else { return lay(placed, top: top) }
        gesture = .move(moved)
        lay(moved.layout, top: top)
    }

    private func withArrivals(_ placements: [SpotPlacement]) -> [SpotPlacement] {
        let arrivals = isHubOpen ? hub.session.arrivals : []
        guard !arrivals.isEmpty else { return placements }
        return panel.room(for: arrivals.map { PanelSpot(size: $0.placement.size, cell: $0.placement.cell) }, among: placements).others
    }

    func searchSize(of entry: Entry) -> SpotSize {
        if entry.role == .answer, entry.size != .strip { return entry.size }
        return entry.item == nil && entry.size.rows == 2 ? SpotSize(columns: panel.columns, rows: 2) : panel.row
    }

    private func lay(_ next: [SpotPlacement], top: CGFloat) {
        laidOutTop = top
        let dropped = next.map { $0.dropped(by: top) }
        if dropped != placements { placements = dropped } else { takePlacements() }
    }

    func mayMove(_ id: String) -> Bool {
        guard let entry = entry(id) else { return false }
        guard !trimmedQuery.isEmpty else {
            return entry.isOnPanel != (visible.contains { $0.id == id } || leftOut.contains(id) || entry.isOnPanel && hasEmptyShape(entry))
        }
        return entry.isFound || entry.spot.joinsSearch
    }

    func searchRowsChanged() {
        guard !trimmedQuery.isEmpty, content != .cards else { return }
        showVisible()
    }

    func noteMiss() {
        guard let search = missedSearch.take() else { return }
        runs.usage.missed(search, at: runs.clock.now())
    }

    func takeQuery(_ text: String) {
        hideAttachments(for: text)
        query = text
    }

    func askAnswers() {
        runs.raise(.query(query))
    }

    static func foundItem(_ card: Entry) -> SpotItem {
        SpotItem(title: card.state.title, subtitle: [card.state.subtitle, card.spot.name].compactMap { $0 }.joined(separator: " "), run: card.id, keywords: card.spot.keywords)
    }

    func markFound(_ id: String) {
        guard !spotListIsStale else { return }
        let card = card(id: id).flatMap { $0.isFound ? Self.foundItem($0) : nil }
        if spotList.all.first(where: { $0.run == id }) != card { spotListIsStale = true }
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
