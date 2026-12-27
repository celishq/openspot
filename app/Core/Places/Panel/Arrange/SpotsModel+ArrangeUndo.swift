import Foundation

extension SpotsModel {
    public func packPanel() {
        asOnePress {
            guard isArranging, gesture == nil, !visible.isEmpty else { return }
            let order = placements.indices.sorted { (placements[$0].row, placements[$0].column) < (placements[$1].row, placements[$1].column) }
            let packed = panel.place(order.map { PanelSpot(size: placements[$0].size, cell: nil) })
            guard packed.count == placements.count else { return }
            let layout = packed.map { SpotPlacement(index: placements[order[$0.index]].index, row: $0.row, column: $0.column, size: $0.size) }.sorted { $0.index < $1.index }
            guard layout.map(\.cell) != placements.map(\.cell) else { return }
            let id = (selectedEntry ?? visible[0]).id
            saveLayout(layout, as: .pack, selecting: id)
        }
    }

    public func undoArrange() {
        asOnePress {
            guard isArranging, gesture == nil, settingsBook.undo.canUndo else { return }
            settingsBook.undo.undo()
        }
    }

    var panelSnapshot: PanelSnapshot {
        let ids = Set(arrangement.choices.map(\.id)).union(entries.map(\.id))
        return PanelSnapshot(cards: Dictionary(uniqueKeysWithValues: ids.map { ($0, arrangement.card(of: $0)) }), columns: panel.columns)
    }

    func keepUndo(of before: PanelSnapshot, as change: PanelChange) {
        guard isArranging else { return }
        registerUndo(of: before, as: change)
    }

    private func registerUndo(of snapshot: PanelSnapshot, as change: PanelChange) {
        let undo = settingsBook.undo
        undo.registerUndo(withTarget: self) { model in
            model.registerUndo(of: model.panelSnapshot, as: change)
            model.restore(snapshot)
        }
        undo.setActionName(change.title)
    }

    private func restore(_ snapshot: PanelSnapshot) {
        asOnePress {
            let next: KeptConfig
            do {
                next = try files.config.change(from: kept) { config in
                    for (id, card) in snapshot.cards where config.arrangement.names(id) || entry(id) != nil { config.arrangement.take(card, of: id) }
                    config.set(columns: snapshot.columns)
                }
            } catch {
                return toast(.failure("Openspot could not undo. \(SpotError.reason(of: error))"))
            }
            change(.move) {
                reload(patching: nil, to: next)
                let layout = PanelLayout(columns: snapshot.columns)
                if layout != panel { panel = layout }
                if selectedEntry == nil { cardPick = .first }
            }
        }
    }

    func forgetArrangements() {
        settingsBook.undo.removeAllActions(withTarget: self)
    }
}
