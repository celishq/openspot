import Foundation

extension SpotsModel {
    func takeShape(of id: String) {
        let run = runsByID[id]
        if run?.isEmptied == true { return leaveEmptied(id) }
        guard movesShape(of: id) else {
            if !leavingCards.contains(id) { run?.landState() }
            return
        }
        let leaves = card(id: id).map(hasEmptyShape) == true
        if leaves { leavingCards.insert(id) }
        asOnePress {
            change(isShown ? .move : nil, { updateVisible() }, completion: { [weak self] in
                if leaves { self?.leavingCards.remove(id) }
                run?.landState()
            })
        }
    }

    private func leaveEmptied(_ id: String) {
        guard let run = runsByID[id] else { return }
        run.isEmptied = false
        snap { updateVisible() }
        leave(id)
        run.landState()
        run.forgetAnswer()
    }

    private func movesShape(of id: String) -> Bool {
        guard content.isFixed, let entry = card(id: id), entry.isOnPanel, !leftOut.contains(id) else { return false }
        let laid = visible.firstIndex { $0.id == id }.flatMap { index in placements.first { $0.index == index } }
        return hasEmptyShape(entry) ? laid != nil : laid?.size != (isArranging ? entry.homeSize : entry.size)
    }

    func hasEmptyShape(_ entry: Entry) -> Bool {
        entry.item == nil && entry.spot.shape.isEmpty && !isArranging
    }
}
