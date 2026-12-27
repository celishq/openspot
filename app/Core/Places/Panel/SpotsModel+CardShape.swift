import Foundation

extension SpotsModel {
    func takeShape(of id: String) {
        let run = runsByID[id]
        if run?.isEmptied == true { return leaveEmptied(id) }
        guard movesShape(of: id) else {
            if !leavingCards.contains(id) { run?.landState() }
            return
        }
        let leaves = card(id: id).map(isHidden) == true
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
        guard searchPane.content.isFixed, let entry = card(id: id), entry.wantsPanel, !leftOut.contains(id) else { return false }
        return placement(of: id)?.size != cardPlaces(of: [entry]).shown.first?.size
    }

    func isHidden(_ entry: Entry) -> Bool {
        entry.isEmpty && !isArranging
    }
}
