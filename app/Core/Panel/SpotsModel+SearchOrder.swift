import Foundation

extension SpotsModel {
    func takeSearchSources() {
        let next = orderedSearchSources()
        if next != searchSources { searchSources = next }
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

    public var hiddenRows: [HiddenRow] {
        config.hiddenRows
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
