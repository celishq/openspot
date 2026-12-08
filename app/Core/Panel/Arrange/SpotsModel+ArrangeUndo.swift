import Foundation

extension SpotsModel {
    static let arrangeUndoLimit = 50

    public func packPanel() {
        asOnePress {
            guard isArranging, gesture == nil, !visible.isEmpty else { return }
            let order = placements.indices.sorted { (placements[$0].row, placements[$0].column) < (placements[$1].row, placements[$1].column) }
            let packed = panel.place(order.map { PanelSpot(size: placements[$0].size, cell: nil) })
            guard packed.count == placements.count else { return }
            let layout = packed.map { SpotPlacement(index: order[$0.index], row: $0.row, column: $0.column, size: $0.size) }.sorted { $0.index < $1.index }
            guard layout.map(\.cell) != placements.map(\.cell) else { return }
            let id = visible[visible.indices.contains(selected) ? selected : 0].id
            saveLayout(layout, as: .pack, selecting: id)
        }
    }

    public func undoArrange() {
        asOnePress {
            guard isArranging, gesture == nil, let last = arrangeUndo.popLast() else { return }
            let next: KeptConfig
            do {
                next = try files.config.change(from: kept) { $0.arrangement = last }
            } catch {
                arrangeUndo.append(last)
                return toast(.failure("Openspot could not undo. \(Self.reason(error))"))
            }
            change(.move) {
                reload(patching: nil, to: next)
                takeUndoState()
            }
        }
    }

    func rememberArrangement() {
        guard isArranging, arrangeUndo.last != arrangement else { return }
        arrangeUndo.append(arrangement)
        if arrangeUndo.count > Self.arrangeUndoLimit { arrangeUndo.removeFirst() }
        takeUndoState()
    }

    var panelSnapshot: PanelSnapshot {
        PanelSnapshot(arrangement: arrangement, columns: panel.columns)
    }

    func tell(_ change: PanelChange, undoing before: PanelSnapshot) {
        guard arranging == .full else { return }
        keepUndo(of: before, named: change.title)
        toast(ToastNote(words: change.words, fix: .undo), undo: { [weak self] in self?.settingsBook.undo.undo() })
    }

    private func keepUndo(of snapshot: PanelSnapshot, named title: String) {
        let undo = settingsBook.undo
        undo.registerUndo(withTarget: self) { model in
            model.keepUndo(of: model.panelSnapshot, named: title)
            model.restore(snapshot)
        }
        undo.setActionName(title)
    }

    private func restore(_ snapshot: PanelSnapshot) {
        asOnePress {
            let next: KeptConfig
            do {
                next = try files.config.change(from: kept) {
                    $0.arrangement = snapshot.arrangement
                    $0.set(columns: snapshot.columns)
                }
            } catch {
                return toast(.failure("Openspot could not undo. \(Self.reason(error))"))
            }
            change(.move) {
                reload(patching: nil, to: next)
                let layout = PanelLayout(columns: snapshot.columns)
                if layout != panel { panel = layout }
                if !visible.indices.contains(selected) { selected = 0 }
            }
        }
    }

    func forgetArrangements() {
        settingsBook.undo.removeAllActions(withTarget: self)
        arrangeUndo = []
        takeUndoState()
    }

    private func takeUndoState() {
        let next = !arrangeUndo.isEmpty
        if canUndoArrange != next { canUndoArrange = next }
    }
}
