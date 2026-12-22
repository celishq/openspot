import AppKit
import OpenspotCore
import SwiftUI

struct LookCanvasDrop: DropDelegate {
    let model: SpotsModel
    let incoming: LookIncoming

    private var spots: HubSpotDrop? {
        model.lookStudio.takesDrop && !model.dropsSpot(SpotPanelDrop.paths) ? nil : HubSpotDrop(model: model)
    }

    func validateDrop(info: DropInfo) -> Bool {
        spots?.validateDrop(info: info) ?? (picture != nil)
    }

    func dropEntered(info: DropInfo) {
        if let spots { return spots.dropEntered(info: info) }
        if let picture { incoming.enter(picture, of: Self.drag, in: model) }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        if let spots { return spots.dropUpdated(info: info) }
        if let picture { incoming.enter(picture, of: Self.drag, in: model) }
        return DropProposal(operation: model.lookStudio.shelf.isReading ? .forbidden : .copy)
    }

    func dropExited(info: DropInfo) {
        spots?.dropExited(info: info)
        incoming.leave()
    }

    func performDrop(info: DropInfo) -> Bool {
        if let spots { return spots.performDrop(info: info) }
        incoming.land(Self.drag)
        guard let picture, !model.lookStudio.shelf.isReading else { return false }
        incoming.take(picture, at: Self.pointer(), in: model)
        return true
    }

    private var picture: URL? {
        SpotPanelDrop.paths.map { URL(fileURLWithPath: $0) }.first(where: LookFileDrop.isPicture)
    }

    private static var drag: Int {
        NSPasteboard(name: .drag).changeCount
    }

    private static func pointer() -> CGPoint {
        let place = NSEvent.mouseLocation
        guard let window = NSApp.orderedWindows.first(where: { $0 is SpotSheetWindow && $0.frame.contains(place) }), let content = window.contentView else { return .zero }
        let point = content.convert(window.convertPoint(fromScreen: place), from: nil)
        return CGPoint(x: point.x, y: content.isFlipped ? point.y : content.bounds.height - point.y)
    }
}
