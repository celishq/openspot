import AppKit
import OpenspotCore
import SwiftUI

struct HubGridPointer: ViewModifier {
    let model: SpotsModel
    @State private var dragged: String?

    func body(content: Content) -> some View {
        content
            .contentShape(Rectangle())
            .onTapGesture(coordinateSpace: .global) { point in
                if let id = row(at: point) { press(id, at: point) }
            }
            .highPriorityGesture(
                DragGesture(coordinateSpace: .global)
                    .onChanged { [model] value in
                        if dragged == nil { dragged = card(at: value.startLocation) }
                        guard let dragged else { return }
                        withTransaction(HubItemDrag.still) { model.dragItem(dragged, to: model.hub.panelPoint(of: value.location), from: model.hub.panelPoint(of: value.startLocation)) }
                    }
                    .onEnded { [model] value in
                        guard dragged != nil else { return }
                        dragged = nil
                        model.dropItem(at: model.hub.panelPoint(of: value.location))
                    }
            )
    }

    private func press(_ id: String, at point: CGPoint) {
        if let face = model.hub.tiles.lazy.flatMap(\.tiles).first(where: { $0.id == id }), let frame = model.hub.frame(inWindowOf: id),
           HubTilePrint(face: face, size: frame.size, look: HubTileLook()).getArea?.offsetBy(dx: frame.minX, dy: frame.minY).contains(point) == true {
            return model.get(id)
        }
        let flags = NSEvent.modifierFlags
        if flags.contains(.command) {
            model.togglePick(id)
        } else if flags.contains(.shift) {
            model.extendPick(to: id)
        } else {
            model.pick(id)
        }
    }

    private func row(at point: CGPoint) -> String? {
        model.hubRow(atWindow: point)
    }

    private func card(at point: CGPoint) -> String? {
        model.hubCard(atWindow: point)
    }
}
