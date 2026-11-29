import Foundation

extension SpotsModel {
    func takeSearchSources() {
        let next = orderedSearchSources()
        if next != searchSources { searchSources = next }
        if config.hiddenRows != hiddenRows { hiddenRows = config.hiddenRows }
    }

    static let spotNames = Spot(id: "openspot/spots", name: "Spots", url: URL(fileURLWithPath: "/"), kind: .list, symbol: "square.grid.2x2", subtitle: "Your spots, by their names", isFound: false, isOnGrid: false)

    private func orderedSearchSources() -> [SearchSource] {
        let spots = [Self.spotNames] + entries.filter { $0.item == nil && $0.spot.places.contains(.search) }.map(\.spot) + [SettingsBook.searchSpot]
        let byID = Dictionary(spots.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return Self.ordered(spots.map(\.id), by: searchOrder).compactMap { byID[$0] }.map {
            SearchSource(id: $0.id, name: $0.name, spot: $0, isOn: isInSearch($0.id))
        }
    }

    func list(of source: SearchSource) -> ItemList {
        switch source.id {
        case Self.spotNames.id: spotList
        case SettingsBook.searchSpot.id: settingsBook.searchRows
        default: sheets[source.id]?.list ?? ItemList()
        }
    }

    var searchOrder: [String] {
        config.searchOrder ?? defaultSearchOrder
    }

    func isInSearch(_ id: String) -> Bool {
        (arrangement.isInSearch(of: id) ?? defaultArrangement.isInSearch(of: id)) != false
    }

    static let otherSources = "*"

    static func ordered(_ ids: [String], by order: [String]) -> [String] {
        let rest = ids.filter { !order.contains($0) }
        let split = order.firstIndex(of: otherSources) ?? order.endIndex
        return order[..<split].filter(ids.contains) + rest + order[split...].filter(ids.contains)
    }

    public func orderSearch(_ ids: [String]) {
        asOnePress {
            do {
                try write(.search) { $0.set(searchOrder: ids) }
            } catch {
                return toast(.failure("Openspot could not save the order of the search. \(Self.reason(error))"))
            }
            takeSearchSources()
            searchRowsChanged()
        }
    }

    public func moveSearch(_ id: String, by step: Int) {
        asOnePress {
            var ids = searchSources.map(\.id)
            guard let from = ids.firstIndex(of: id), ids.indices.contains(from + step) else { return }
            ids.swapAt(from, from + step)
            orderSearch(ids)
        }
    }

    public func hideFromSearch(_ row: HiddenRow) {
        asOnePress {
            do {
                try write(.search) { $0.hide(row) }
            } catch {
                return toast(.failure("Openspot could not hide the row from the search. \(Self.reason(error))"))
            }
            searchRowsChanged()
        }
    }

    public func showInSearch(_ row: HiddenRow) {
        asOnePress {
            do {
                try write(.search) { $0.show(row) }
            } catch {
                return toast(.failure("Openspot could not show the row in the search again. \(Self.reason(error))"))
            }
            searchRowsChanged()
        }
    }

    public func hideFromSearch(_ run: String, of spot: String) -> HiddenRow {
        let title = spot == Self.spotNames.id ? entry(run)?.state.title : searchSources.first { $0.id == spot }.flatMap { list(of: $0).all.first { $0.run == run }?.title }
        let row = HiddenRow(spot: spot, run: run, title: title ?? run)
        hideFromSearch(row)
        return row
    }

    func hiddenRow(of target: Target) -> HiddenRow? {
        let row = target.item ?? target.entry.item
        guard openSheetID == nil, content == .search, row?.isNewRow != true else { return nil }
        let found = foundSpots.first { found in
            guard let row else { return found.item == nil && found.id == target.entry.id }
            return found.spot.id == target.entry.spot.id && found.item?.run == row.run
        }
        guard let found else { return nil }
        guard let item = found.item else { return HiddenRow(spot: Self.spotNames.id, run: found.id, title: found.state.title) }
        return HiddenRow(spot: found.spot.id, run: item.run, title: item.title)
    }

    func hide(_ target: Target) {
        guard let row = hiddenRow(of: target) else { return }
        hideFromSearch(row)
        guard hiddenRows.contains(row) else { return }
        toast(ToastNote(words: "\(row.title) is hidden from the search.", fix: .showInSearch(row)))
    }

    public func setSearch(_ isOn: Bool, of id: String) {
        asOnePress {
            do {
                try write(.spots) { $0.arrangement.set(isInSearch: isOn, of: id) }
            } catch {
                return toast(.failure("Openspot could not save the search of the spot. \(Self.reason(error))"))
            }
            rebuildEntries()
            searchRowsChanged()
        }
    }
}
