import AppKit
import OpenspotCore
import SwiftUI

struct SpotPanelDrop: DropDelegate {
    let model: SpotsModel
    let incoming: LookIncoming?
    @Binding var target: String?

    static var paths: [String] {
        paths(on: NSPasteboard(name: .drag))
    }

    static func paths(on pasteboard: NSPasteboard) -> [String] {
        let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL]
        return urls?.map(\.path) ?? []
    }

    private var look: LookCanvasDrop? {
        incoming.flatMap { model.lookStudio.takesDrop ? LookCanvasDrop(model: model, incoming: $0) : nil }
    }

    func validateDrop(info: DropInfo) -> Bool {
        if let look { return look.validateDrop(info: info) }
        model.followDrag()
        return !model.incomingDrop.paths.isEmpty
    }

    func dropEntered(info: DropInfo) {
        if let look { return look.dropEntered(info: info) }
        _ = dropUpdated(info: info)
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        if let look { return look.dropUpdated(info: info) }
        let taker = model.card(at: info.location).flatMap { model.takesDrag($0) ? $0 : nil }
        if target != taker { target = taker }
        return DropProposal(operation: taker != nil || model.dropsSpot(model.incomingDrop.paths) ? .copy : .forbidden)
    }

    func dropExited(info: DropInfo) {
        look?.dropExited(info: info)
        target = nil
    }

    func performDrop(info: DropInfo) -> Bool {
        if let look { return look.performDrop(info: info) }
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
