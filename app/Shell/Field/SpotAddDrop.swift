import OpenspotCore
import SwiftUI

struct SpotAddDrop: DropDelegate {
    let model: SpotsModel
    let incoming: LookIncoming?

    private var look: LookCanvasDrop? {
        incoming.flatMap { model.lookStudio.takesDrop ? LookCanvasDrop(model: model, incoming: $0) : nil }
    }

    func validateDrop(info: DropInfo) -> Bool {
        if let look { return look.validateDrop(info: info) }
        model.followDrag()
        return !SpotPanelDrop.paths.isEmpty
    }

    func dropEntered(info: DropInfo) {
        look?.dropEntered(info: info)
    }

    func dropExited(info: DropInfo) {
        look?.dropExited(info: info)
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        if let look { return look.dropUpdated(info: info) }
        return DropProposal(operation: model.dropsSpot(SpotPanelDrop.paths) ? .copy : .forbidden)
    }

    func performDrop(info: DropInfo) -> Bool {
        if let look { return look.performDrop(info: info) }
        let paths = SpotPanelDrop.paths
        guard model.dropsSpot(paths) else { return false }
        model.openInStore(paths.map { URL(fileURLWithPath: $0) })
        return true
    }
}
