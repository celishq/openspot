import Foundation

extension SpotsModel {
    public func arranges(_ entry: Entry) -> Bool {
        entry.canLeavePanel && entry.spot.hasCard
    }

    func countOffPanelSpots(placed: Set<String>) {
        let count = cards.filter { !placed.contains($0.id) && arranges($0) }.count
        if count != offPanelSpots { offPanelSpots = count }
    }

    public func panelSpots() -> [ArrangedSpot] {
        let placed = Set(placedCards().map(\.id))
        let spots = cards.filter(arranges).sorted { $0.spot.comesBefore($1.spot) }
        let listed = { (entry: Entry) in
            ArrangedSpot(id: entry.id, name: entry.spot.name, icon: entry.spot.picture, isOnPanel: placed.contains(entry.id))
        }
        return spots.filter { !placed.contains($0.id) }.map(listed) + spots.filter { placed.contains($0.id) }.map(listed)
    }

    @discardableResult
    public func top(_ id: String, selects: Bool = false) -> PanelPlace {
        asOnePress { place(id, at: PanelCell(row: 0, column: 0), selects: selects) }
    }

    @discardableResult
    public func addToPanel(_ id: String) -> PanelPlace {
        asOnePress { add(id, at: firstFreeCell) }
    }

    @discardableResult
    func add(_ id: String, at cell: PanelCell, ending: () -> Void = {}, landed: @escaping @MainActor () -> Void = {}) -> PanelPlace {
        let place = place(id, at: cell, ending: ending, landed: landed)
        if place == .full { toast(.failure(PanelPlace.fullWords)) }
        return place
    }

    var firstFreeCell: PanelCell {
        openRows.freeCells.first ?? PanelCell(row: 0, column: 0)
    }

    func place(_ id: String, at first: PanelCell, selects: Bool = false, ending: () -> Void = {}, landed: @escaping @MainActor () -> Void = {}) -> PanelPlace {
        guard let entry = card(id: id), arranges(entry) else { return .unknown }
        guard let (others, laid) = addition(of: entry, at: first) else { return .full }
        saveLayout(laid, as: .add, of: others + [entry], selecting: id, ending: ending, landed: landed, also: { $0.set(isOnPanel: true, of: id) })
        if selects { _ = showCard(id) }
        return .placed
    }

    func addition(of entry: Entry, at first: PanelCell) -> (others: [Entry], laid: [SpotPlacement])? {
        let others = placedCards().filter { $0.id != entry.id }
        let size = panel.size(of: entry.ownSize, at: first, among: [], choices: sizes(of: entry))
        let spots = others.map { $0.panelSpot(in: panel) } + [PanelSpot(size: size, cell: first)]
        let laid = panel.place(spots, first: [others.count])
        return laid.count == spots.count ? (others, laid) : nil
    }

    @discardableResult
    public func showInstalled(_ id: String, at cell: PanelCell? = nil) -> PanelPlace {
        asOnePress {
            let placed = cell.map { place(id, at: $0, ending: { hub.session.arrivals.removeAll { $0.id == id } }) } ?? top(id)
            runs.installed(id, keepsPanel: form != nil || openSheetID != nil)
            if let entry = entry(id), entry.spot.needs.contains(where: { $0.action == nil }) { grantAfterInstall(entry) }
            return placed
        }
    }

    @discardableResult
    public func takeOff(_ id: String) -> Bool {
        guard placedCards().contains(where: { $0.id == id }) else { return false }
        takeOffPanel(id)
        return !placedCards().contains { $0.id == id }
    }

    func isOnPanel(_ entry: Entry) -> Bool {
        placedCards().contains { $0.id == entry.id }
    }

    func isOffPanel(_ entry: Entry) -> Bool {
        arranges(entry) && !placedCards().contains { $0.id == entry.id }
    }
}
