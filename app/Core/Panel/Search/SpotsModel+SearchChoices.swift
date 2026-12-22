import Foundation

extension SpotsModel {
    func takeSearchSources() {
        let next = orderedSearchSources()
        if next != searchSources {
            searchSources = next
            spotListIsStale = true
        }
        let words = Dictionary(config.search.aliases.map { ($0.entry, $0.word) }, uniquingKeysWith: { first, _ in first })
        if words != aliasWords { aliasWords = words }
        answersBelow = Set(searchOrder.drop { $0 != Self.otherSources }.dropFirst())
        let hiding = next.filter { !$0.hidden.isEmpty }
        if hiding != hiddenSources { hiddenSources = hiding }
    }

    static let spotNames = Spot(id: "openspot/spots", name: "Spots", url: URL(fileURLWithPath: "/"), kind: .list, symbol: "square.grid.2x2", subtitle: "Your spots, by their names", isFound: false, isOnPanel: false)

    private func orderedSearchSources() -> [SearchSource] {
        let spots = [loaded(Self.spotNames)] + entries.filter { $0.item == nil && $0.spot.joinsSearch }.map(\.spot) + [loaded(SettingsBook.searchSpot)]
        let byID = Dictionary(spots.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return Self.ordered(spots.map(\.id), by: searchOrder).compactMap { byID[$0] }.map {
            SearchSource(id: $0.id, name: $0.name, spot: $0, isOn: isInSearch($0.id), hidden: config.search.hidden(of: $0.id), aliases: aliases(in: $0.id))
        }
    }

    private func aliases(in source: String) -> [String: String] {
        let kept = config.search.aliases.filter { source == Self.spotNames.id ? $0.run == nil : $0.run != nil && $0.spot == source }
        return Dictionary(kept.map { ($0.run ?? $0.spot, $0.word) }, uniquingKeysWith: { first, _ in first })
    }

    private func loaded(_ builtIn: Spot) -> Spot {
        entry(builtIn.id)?.spot ?? builtIn
    }

    func list(of source: SearchSource) -> ItemList {
        switch source.id {
        case Self.spotNames.id: spotList
        case SettingsBook.searchSpot.id: settingsBook.searchRows
        default: showsItems(of: source) ? runsByID[source.id]?.list ?? ItemList() : ItemList()
        }
    }

    func showsItems(of source: SearchSource) -> Bool {
        source.id == SettingsBook.searchSpot.id || source.spot.showsRowsInSearch && arrangement.isOn(.searchItems, of: source.id, over: defaultArrangement) == true
    }

    var searchOrder: [String] {
        config.search.order ?? defaultSearchOrder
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
                try apply(change)
            } catch {
                toast(.failure(Self.reason(error)))
            }
        }
    }

    func apply(_ change: SearchChange) throws {
        try saveSearch {
            switch change {
            case .order(let ids):
                try write(.search) { $0.change { $0.order(ids) } }
            case .turn(let id, let place, let isOn):
                try write(.spots) { $0.arrangement.set(place, isOn: isOn, of: id) }
                rebuildEntries()
            case .hide(let spot, let run):
                let row = HiddenRow(spot: spot, run: run, title: title(ofRow: run, in: spot))
                try write(.search) { $0.change { $0.hide(row) } }
            case .unhide(let spot, let run):
                try write(.search) { $0.change { $0.unhide(HiddenRow(spot: spot, run: run, title: run)) } }
            }
        }
    }

    func saveSearch(_ work: () throws -> Void) throws {
        try asOnePress {
            do {
                try work()
            } catch {
                throw SpotError.failed(1, "Openspot could not save the search. \(Self.reason(error))")
            }
            takeSearchSources()
            searchRowsChanged()
        }
    }

    func title(ofRow run: String, in spot: String) -> String {
        if spot == Self.spotNames.id { return entry(run)?.state.title ?? run }
        return searchSources.first { $0.id == spot }.flatMap { list(of: $0).all.first { $0.run == run }?.title } ?? run
    }

    func searchRow(of entry: Entry?) -> (spot: String, run: String)? {
        guard openSheetID == nil, content == .search, let entry, entry.role == .card || entry.role == .item, entry.item?.isNewRow != true else { return nil }
        return entry.item.map { (entry.spot.id, $0.run) } ?? (Self.spotNames.id, entry.id)
    }

    func hideSelectedRow() {
        guard let (spot, run) = searchRow(of: selectedEntry) else { return }
        changeSearch(.hide(spot: spot, run: run))
        guard let row = config.search.hidden.first(where: { $0.spot == spot && $0.run == run }) else { return }
        toast(ToastNote(words: "\(row.title) is hidden from the search.", fix: .unhide(row)))
    }
}
