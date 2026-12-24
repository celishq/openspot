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
        asOnePress { place(id, at: firstFreeCell, selects: false) }
    }

    var firstFreeCell: PanelCell {
        freeCells.first ?? PanelCell(row: 0, column: 0)
    }

    func place(_ id: String, at first: PanelCell, selects: Bool = false, ending: () -> Void = {}, landed: @escaping @MainActor () -> Void = {}) -> PanelPlace {
        guard let entry = card(id: id), arranges(entry) else { return .unknown }
        guard let (others, laid) = addition(of: entry, at: first) else { return .tooLarge }
        let placed = Set(laid.map(\.index))
        let off = others.indices.filter { !placed.contains($0) }.map { others[$0] }
        saveLayout(laid, as: .add, of: others + [entry], selecting: id, ending: ending, landed: landed, also: { choices in
            choices.set(isOnPanel: true, of: id)
            for spot in off { choices.set(isOnPanel: false, of: spot.id) }
        })
        if selects { _ = showCard(id) }
        return .placed(off: off.map(\.spot.name))
    }

    func addition(of entry: Entry, at first: PanelCell) -> (others: [Entry], laid: [SpotPlacement])? {
        let others = placedCards().filter { $0.id != entry.id }
        let size = panel.size(of: entry.ownSize, at: first, among: [], choices: sizes(of: entry))
        let spots = others.map { $0.panelSpot(in: panel) } + [PanelSpot(size: size, cell: first)]
        let laid = panel.place(spots, first: [others.count])
        return laid.contains(where: { $0.index == others.count }) ? (others, laid) : nil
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

    func cardPlaces(of spots: [Entry]) -> CardPlaces {
        CardPlaces(of: spots.map { $0.panelSpot(in: panel) }, in: panel, isArranging: isArranging)
    }

    func placedCards() -> [Entry] {
        let spots = cards.filter(\.isOnPanel)
        return cardPlaces(of: spots).own.map { spots[$0.index] }
    }
}
