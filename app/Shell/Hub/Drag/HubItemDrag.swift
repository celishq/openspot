import OpenspotCore
import SwiftUI

struct HubItemDrag: ViewModifier {
    let model: SpotsModel
    let id: String
    var holdsWhereGrabbed = false
    var isOn = true

    func body(content: Content) -> some View {
        content.highPriorityGesture(
            DragGesture(coordinateSpace: .global)
                .onChanged { [model, id, holdsWhereGrabbed] value in
                    var still = Transaction()
                    still.tracksVelocity = false
                    let start = holdsWhereGrabbed ? model.hub.panelPoint(of: value.startLocation) : nil
                    withTransaction(still) { model.dragItem(id, to: model.hub.panelPoint(of: value.location), from: start) }
                }
                .onEnded { [model] value in
                    model.dropItem(at: model.hub.panelPoint(of: value.location))
                },
            including: isOn ? .all : .subviews
        )
    }}
