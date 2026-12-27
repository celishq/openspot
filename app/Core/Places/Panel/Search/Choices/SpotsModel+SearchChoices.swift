import Foundation

extension SpotsModel {
    func takeSearchSources() {
        let next = orderedSearchSources()
        if next != searchPane.sources {
            searchPane.sources = next
            searchPane.makeStale()
        }
        let words = Dictionary(config.search.aliases.map { ($0.row.id, $0.word) }, uniquingKeysWith: { first, _ in first })
        if words != searchPane.aliasWords {
            searchPane.aliasWords = words
            takePanePreview()
        }
        searchPane.answersBelow = Set(searchOrder.drop { $0 != Self.otherSources }.dropFirst())
        let hiding = next.filter { !$0.hidden.isEmpty }
        if hiding != searchPane.hiddenSources { searchPane.hiddenSources = hiding }
    }

    static let spotNames = Spot(id: SearchRow.names, name: "Spots", url: URL(fileURLWithPath: "/"), kind: .list, symbol: "square.grid.2x2", subtitle: "Your spots, by their names", isFound: false, isOnPanel: false)

    private func orderedSearchSources() -> [SearchSource] {
        let spots = [shown(Self.spotNames)] + entries.filter { $0.item == nil && $0.spot.joinsSearch }.map(\.spot) + [shown(SettingsBook.searchSpot)]
        let byID = Dictionary(spots.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return Self.ordered(spots.map(\.id), by: searchOrder).compactMap { byID[$0] }.map {
            SearchSource(id: $0.id, name: $0.name, spot: $0, isOn: isInSearch($0.id), hidden: config.search.hidden(in: $0.id), aliases: config.search.aliases(in: $0.id))
        }
    }

    private func shown(_ builtIn: Spot) -> Spot {
        entry(builtIn.id)?.spot ?? builtIn
    }

    func list(of source: SearchSource) -> ItemList {
        switch source.id {
        case Self.spotNames.id: searchPane.spots
        case SettingsBook.searchSpot.id: settingsBook.searchRows
        default: showsItems(of: source) ? runsByID[source.id]?.list ?? ItemList() : ItemList()
        }
    }

    func showsItems(of source: SearchSource) -> Bool {
        source.id == SettingsBook.searchSpot.id || source.spot.showsRowsInSearch && arrangement.isOn(.searchItems, of: source.id, over: defaultArrangement) == true
    }

    var searchOrder: [String] {
        config.search.order ?? defaults.search.order ?? []
    }

    func isInSearch(_ id: String) -> Bool {
        arrangement.isInSearch(of: id, over: defaultArrangement)
    }

    static let otherSources = "*"

    static func ordered(_ ids: [String], by order: [String]) -> [String] {
        let rest = ids.filter { !order.contains($0) }
        let split = order.firstIndex(of: otherSources) ?? order.endIndex
        return order[..<split].filter(ids.contains) + rest + order[split...].filter(ids.contains)
    }

    public func changeSearch(_ change: SearchChange) {
        asOnePress {
            do {
                try saveChange(change)
            } catch {
                toast(.failure(SpotError.reason(of: error)))
            }
        }
    }

    func saveChange(_ change: SearchChange) throws {
        try saveSearch {
            switch change {
            case .order(let ids):
                try write(.search) { $0.change { $0.order(ids) } }
            case .turn(let id, let place, let isOn):
                try write(.spots) { $0.arrangement.set(place, isOn: isOn, of: id) }
                rebuildEntries()
            case .hide(let row):
                let titled = row.titled(title(of: row))
                try write(.search) { $0.change { $0.hide(titled) } }
            case .unhide(let row):
                try write(.search) { $0.change { $0.unhide(row) } }
            }
        }
    }

    func saveSearch(_ work: () throws -> Void) throws {
        try asOnePress {
            do {
                try work()
            } catch {
                throw SpotError.failed(1, "Openspot could not save the search. \(SpotError.reason(of: error))")
            }
            takeSearchSources()
            searchRowsChanged()
        }
    }

    func title(of row: SearchRow) -> String {
        guard let run = row.run else { return entry(row.spot)?.state.title ?? row.title }
        return searchPane.sources.first { $0.id == row.source }.flatMap { list(of: $0).all.first { $0.run == run }?.title } ?? row.title
    }

    func found(_ row: SearchRow) -> Entry? {
        guard let source = searchPane.sources.first(where: { $0.id == row.source }), source.isOn, !source.hiddenRuns.contains(row.item) else { return nil }
        guard let run = row.run else { return cards.first { $0.id == row.spot && $0.isFound } }
        let list = list(of: source)
        guard list.search != .off else { return nil }
        return list.all.first { $0.run == run }.map { Entry(spot: source.spot, item: $0) }
    }

    func searchRow(of entry: Entry?) -> SearchRow? {
        guard openSheetID == nil, searchPane.content == .search, let entry, entry.role == .card || entry.role == .item, entry.item?.isNewRow != true else { return nil }
        return SearchRow(spot: entry.spot.id, run: entry.item?.run, title: entry.state.title)
    }

    func hideSelectedRow() {
        guard let row = searchRow(of: selectedEntry) else { return }
        changeSearch(.hide(row))
        guard let hidden = config.search.hidden.first(where: { $0.id == row.id }) else { return }
        toast(ToastNote(words: "\(hidden.title) is hidden from the search.", fix: .unhide(hidden)))
    }
}
