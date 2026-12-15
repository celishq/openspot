import OpenspotCore
import SwiftUI

struct HubGridPointer: ViewModifier {
    let model: SpotsModel
    @State private var dragged: String?

    func body(content: Content) -> some View {
        content
            .contentShape(Rectangle())
            .onTapGesture(coordinateSpace: .global) { point in
                if let id = row(at: point) { HubTile.click(id, in: model) }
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

    private func row(at point: CGPoint) -> String? {
        model.hubRow(atWindow: point)
    }

    private func card(at point: CGPoint) -> String? {
        model.hubCard(atWindow: point)
    }
}
