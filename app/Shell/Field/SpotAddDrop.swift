import OpenspotCore
import SwiftUI

struct SpotAddDrop: DropDelegate {
    let model: SpotsModel

    func validateDrop(info: DropInfo) -> Bool {
        model.followDrag()
        return !SpotPanelDrop.paths.isEmpty
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: model.dropsSpot(SpotPanelDrop.paths) ? .copy : .forbidden)
    }

    func performDrop(info: DropInfo) -> Bool {
        let paths = SpotPanelDrop.paths
        guard model.dropsSpot(paths) else { return false }
        model.openInStore(paths.map { URL(fileURLWithPath: $0) })
        return true
    }
}
