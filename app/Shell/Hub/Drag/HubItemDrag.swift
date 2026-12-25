import OpenspotCore
import SwiftUI

struct HubItemDrag: ViewModifier {
    let model: SpotsModel
    let id: String

    func body(content: Content) -> some View {
        content.highPriorityGesture(
            DragGesture(coordinateSpace: .global)
                .onChanged { [model, id] value in
                    withTransaction(Self.still) { model.dragItem(id, to: model.hub.pane.panelPoint(of: value.location), from: model.hub.pane.panelPoint(of: value.startLocation)) }
                }
                .onEnded { [model] value in
                    model.dropItem(at: model.hub.pane.panelPoint(of: value.location))
                }
        )
    }

    static var still: Transaction {
        var still = Transaction()
        still.tracksVelocity = false
        return still
    }
}
