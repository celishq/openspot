import Foundation

extension SpotsModel {
    func cardPlaces(of spots: [Entry]) -> CardPlaces {
        CardPlaces(of: spots.map { $0.panelSpot(in: panel) }, in: panel, isArranging: isArranging)
    }

    func placedCards() -> [Entry] {
        let spots = cards.filter(\.wantsPanel)
        return cardPlaces(of: spots).own.map { spots[$0.index] }
    }

    public func placement(of id: String) -> SpotPlacement? {
        visible.firstIndex { $0.id == id }.flatMap(placements.at)
    }

    public var selectedPlacement: SpotPlacement? {
        placements.at(selection.card)
    }

    func takeVisible(_ next: [Entry]) {
        searchPane.holdsRows = false
        let isFixed = searchPane.content.isFixed
        if isPanelFixed != isFixed { isPanelFixed = isFixed }
        if isFixed, let placed = gesture?.placed {
            let shown = Set(visible.map(\.id))
            let isWhole = drag?.isGuest != true || next.allSatisfy { shown.contains($0.id) || leftOut.contains($0.id) }
            if isWhole, placed.panel == panel, next.filter({ shown.contains($0.id) }) == visible {
                lay(placed.layout)
                return
            }
            if drag?.isGuest != true { dropGesture() }
        }
        let places = isFixed ? cardPlaces(of: next) : nil
        ownPlacements = isArranging ? nil : places?.own
        let laid = places?.shown ?? panel.list(next.map(searchSize))
        let shown = laid.map { next[$0.index] }
        if shown != visible { visible = shown }
        if let places {
            let placed = Set(places.own.map { next[$0.index].id })
            let left = Set(next.map(\.id)).subtracting(placed)
            if left != leftOut { leftOut = left }
            runs.take(panel: placed)
            countOffPanelSpots(placed: placed)
        }
        let placed = withArrivals(laid.enumerated().map { $0.element.reindexed($0.offset) })
        guard isFixed, let moved = drag?.among(placed) else { return lay(placed) }
        gesture = .move(moved)
        lay(moved.layout)
    }

    private func withArrivals(_ placements: [SpotPlacement]) -> [SpotPlacement] {
        let arrivals = isHubOpen ? hub.session.arrivals : []
        guard !arrivals.isEmpty else { return placements }
        return panel.room(for: arrivals.map { PanelSpot(size: $0.placement.size, cell: $0.placement.cell) }, among: placements).others
    }

    private func lay(_ next: [SpotPlacement]) {
        if next != placements { placements = next } else { takePlacements() }
    }
}
