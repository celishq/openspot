import Foundation

extension SpotsModel {
    public func arranges(_ entry: Entry) -> Bool {
        takesOffPanel(entry) && entry.spot.isCard && entry.spot.places.contains(.panel)
    }

    public func searchShelf(_ text: String) {
        asOnePress { _ = shelf.search(text) }
    }

    func takeOffPanelSpots(placed: Set<String>) {
        shelf.take(offPanel: cards
            .filter { !placed.contains($0.id) && arranges($0) }
            .sorted { $0.spot.comesBefore($1.spot) })
    }

    public func panelSpots() -> [ArrangedSpot] {
        let placed = Set(laidPanel().spots.map(\.id))
        let spots = cards.filter(arranges).sorted { $0.spot.comesBefore($1.spot) }
        let listed = { (entry: Entry) in
            ArrangedSpot(id: entry.id, name: entry.spot.name, icon: entry.spot.picture, isOnPanel: placed.contains(entry.id))
        }
        return spots.filter { !placed.contains($0.id) }.map(listed) + spots.filter { placed.contains($0.id) }.map(listed)
    }

    public func putOnTop(_ id: String) -> PanelTop {
        asOnePress {
            guard let entry = card(id: id), arranges(entry) else { return .unknown }
            let top = PanelCell(row: 0, column: 0)
            let others = laidPanel().spots.filter { $0.id != id }
            let size = panel.size(of: entry.size, at: top, among: [], choices: sizes(of: entry))
            let spots = others.map { PanelSpot(size: $0.size, cell: $0.cell(in: panel)) } + [PanelSpot(size: size, cell: top)]
            let laid = panel.place(spots, first: others.count)
            guard laid.contains(where: { $0.index == others.count }) else { return .tooLarge }
            let placed = Set(laid.map(\.index))
            let off = others.indices.filter { !placed.contains($0) }.map { others[$0] }
            saveLayout(laid, of: others + [entry], selecting: id, also: { choices in
                choices.set(isOnPanel: true, of: id)
                for spot in off { choices.set(isOnPanel: false, of: spot.id) }
            })
            return .placed(off: off.map(\.spot.name))
        }
    }

    @discardableResult
    public func showInstalled(_ id: String) -> PanelTop {
        asOnePress {
            let top = putOnTop(id)
            let keepsPanel = form != nil || openSheetID != nil
            if !keepsPanel { _ = showCard(id) }
            runs.installed(id, keepsPanel: keepsPanel)
            return top
        }
    }

    private func laidPanel() -> (spots: [Entry], placements: [SpotPlacement]) {
        let shown = cards.filter(\.isOnPanel)
        let laid = panel.place(shown.map { PanelSpot(size: $0.size, cell: $0.cell(in: panel)) })
        return (laid.map { shown[$0.index] }, laid.enumerated().map { $0.element.reindexed($0.offset) })
    }

    public func dragShelfSpot(_ id: String, by translation: CGSize) {
        guard arranging == .full, gesture == nil || pin != nil, let origin = shelf.origin(of: id) else { return }
        let corner = CGPoint(x: origin.x + translation.width, y: origin.y + translation.height)
        if lift.origin != corner { lift.origin = corner }
        if pin?.id != id {
            guard let entry = shelf.offPanel.first(where: { $0.id == id }) else { return }
            let panel = SpotTokens.panelOrigin()
            let lifted = SpotPin(
                id: id,
                start: CGPoint(x: origin.x - panel.x, y: origin.y - panel.y),
                size: entry.size,
                choices: sizes(of: entry),
                panel: self.panel,
                placements: placements,
                ids: visible.map { self.takesOffPanel($0) ? $0.id : nil }
            )
            tip = nil
            change(.move) {
                gesture = .pin(lifted)
                carry = SpotCarry(entry: entry, size: lifted.size)
            }
        }
        guard let pin else { return }
        pointerMove = translation
        let next = pin.moved(by: translation)
        guard next != pin else { return stopDragWait() }
        guard let cell = next.target?.cell else {
            stopDragWait()
            return show(next)
        }
        afterRest(at: cell) {
            guard let pin = self.pin, let move = self.pointerMove else { return }
            self.show(pin.moved(by: move))
        }
    }

    private func show(_ next: SpotPin) {
        guard let pin, next != pin else { return }
        change(.move) {
            gesture = .pin(next)
            if carry?.size != next.carriedSize { carry?.size = next.carriedSize }
            if next.layout != pin.layout { updateVisible() }
        }
    }

    public func dropShelfSpot(by translation: CGSize) {
        asOnePress {
            guard let pin = pin?.moved(by: translation) else { return }
            stopDragWait()
            pointerMove = nil
            guard let target = pin.target, let entry = shelf.offPanel.first(where: { $0.id == pin.id }) else { return moveOnShelf(pin.id, by: translation) }
            var spots = visible
            var layout = pin.layout
            let placement = { (index: Int) in SpotPlacement(index: index, row: target.cell.row, column: target.cell.column, size: target.size) }
            var leaving: String?
            switch target {
            case .slot:
                layout.append(placement(spots.count))
                spots.append(entry)
            case .swap(let id, _, _):
                guard let index = spots.firstIndex(where: { $0.id == id }) else { return cancelPin() }
                spots[index] = entry
                layout[index] = placement(index)
                leaving = id
            }
            saveLayout(layout, of: spots, selecting: pin.id, ending: {
                gesture = nil
                landing = pin.id
            }, landed: { self.endLanding(of: pin.id) }, also: { choices in
                choices.set(isOnPanel: true, of: pin.id)
                if let leaving { choices.set(isOnPanel: false, of: leaving) }
            })
        }
    }

    private func moveOnShelf(_ id: String, by translation: CGSize) {
        guard let origin = shelf.origin(of: id), let entry = shelf.spots.first(where: { $0.id == id }),
              let slot = shelf.slot(at: CGPoint(x: origin.x + translation.width, y: origin.y + translation.height), size: entry.size) else { return cancelPin() }
        stopDragWait()
        pointerMove = nil
        change(.move, {
            gesture = nil
            shelf.lay(placing: (id, slot))
            carryToShelf()
            updateVisible()
        }, completion: { self.endLanding(of: id) })
    }

    func cancelPin() {
        guard pin != nil else { return }
        stopDragWait()
        pointerMove = nil
        change(.move) {
            gesture = nil
            carry = nil
            updateVisible()
        }
    }

    @discardableResult
    public func pin(_ id: String) -> PanelPin {
        asOnePress {
            guard let entry = card(id: id), arranges(entry) else { return .unknown }
            let (spots, layout) = laidPanel()
            guard !spots.contains(where: { $0.id == id }) else { return .onPanel }
            let choices = sizes(of: entry)
            let slots = panel.freeCells(around: layout)
            guard let slot = slots.lazy.compactMap({ slot in self.panel.fit(entry.size, at: slot, among: layout, choices: choices).map { (slot, $0) } }).first else { return .full }
            let placement = SpotPlacement(index: spots.count, row: slot.0.row, column: slot.0.column, size: slot.1)
            saveLayout(layout + [placement], of: spots + [entry], selecting: id, also: { $0.set(isOnPanel: true, of: id) })
            return .pinned(slot.0)
        }
    }
}
