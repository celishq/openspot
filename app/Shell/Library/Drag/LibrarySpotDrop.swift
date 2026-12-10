import OpenspotCore
import SwiftUI

struct LibrarySpotDrop: DropDelegate {
    let model: SpotsModel

    func validateDrop(info: DropInfo) -> Bool {
        model.followDrag()
        return model.dropsSpot(SpotPanelDrop.paths)
    }

    func dropEntered(info: DropInfo) {
        model.dragOverLibrary(true)
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: .copy)
    }

    func dropExited(info: DropInfo) {
        model.dragOverLibrary(false)
    }

    func performDrop(info: DropInfo) -> Bool {
        let paths = SpotPanelDrop.paths
        guard model.dropsSpot(paths) else { return false }
        model.openInStore(paths.map { URL(fileURLWithPath: $0) })
        return true
    }
}
