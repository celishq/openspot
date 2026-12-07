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
            saveLayout(layout, selecting: id)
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

    func forgetArrangements() {
        arrangeUndo = []
        takeUndoState()
    }

    private func takeUndoState() {
        let next = !arrangeUndo.isEmpty
        if canUndoArrange != next { canUndoArrange = next }
    }
}
