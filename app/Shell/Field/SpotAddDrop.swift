import OpenspotCore
import SwiftUI

struct SpotAddDrop: DropDelegate {
    let model: SpotsModel

    func validateDrop(info: DropInfo) -> Bool {
        model.followDrag()
        return !SpotGridDrop.paths.isEmpty
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: model.dropsSpot(SpotGridDrop.paths) ? .copy : .forbidden)
    }

    func performDrop(info: DropInfo) -> Bool {
        let paths = SpotGridDrop.paths
        guard model.dropsSpot(paths) else { return false }
        model.openInStore(paths.map { URL(fileURLWithPath: $0) })
        return true
    }
}
