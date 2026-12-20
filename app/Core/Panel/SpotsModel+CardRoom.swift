import Foundation

extension SpotsModel {
    func takeRoom(of id: String) {
        guard content.isFixed, let entry = card(id: id), entry.isOnPanel, !leftOut.contains(id) else { return }
        let laid = visible.firstIndex { $0.id == id }.flatMap { index in placements.first { $0.index == index } }
        guard hidesEmpty(entry) ? laid != nil : laid?.size != entry.size else { return }
        asOnePress {
            change(isShown ? .move : nil) { updateVisible() }
        }
    }

    func hidesEmpty(_ entry: Entry) -> Bool {
        entry.item == nil && entry.spot.room.isEmpty && !isArranging
    }
}
