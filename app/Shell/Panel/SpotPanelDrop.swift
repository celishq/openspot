import AppKit
import OpenspotCore
import SwiftUI

struct SpotPanelDrop: DropDelegate {
    let model: SpotsModel
    @Binding var target: String?

    static var paths: [String] {
        paths(on: NSPasteboard(name: .drag))
    }

    static func paths(on pasteboard: NSPasteboard) -> [String] {
        let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL]
        return urls?.map(\.path) ?? []
    }

    func validateDrop(info: DropInfo) -> Bool {
        model.followDrag()
        return !model.incomingDrop.paths.isEmpty
    }

    func dropEntered(info: DropInfo) {
        _ = dropUpdated(info: info)
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        let taker = model.card(at: info.location).flatMap { model.takesDrag($0) ? $0 : nil }
        if target != taker { target = taker }
        return DropProposal(operation: taker != nil || model.dropsSpot(model.incomingDrop.paths) ? .copy : .forbidden)
    }

    func dropExited(info: DropInfo) {
        target = nil
    }

    func performDrop(info: DropInfo) -> Bool {
        target = nil
        let paths = Self.paths
        if model.dropsSpot(paths) {
            model.openInStore(paths.map { URL(fileURLWithPath: $0) })
            return true
        }
        guard let id = model.card(at: info.location) else { return false }
        return model.drop(paths, on: id)
    }
}
