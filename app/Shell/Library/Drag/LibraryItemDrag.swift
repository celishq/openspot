import OpenspotCore
import SwiftUI

struct LibraryItemDrag: ViewModifier {
    let model: SpotsModel
    let id: String
    var holdsWhereGrabbed = false

    func body(content: Content) -> some View {
        content.highPriorityGesture(
            DragGesture(coordinateSpace: .global)
                .onChanged { [model, id, holdsWhereGrabbed] value in
                    var still = Transaction()
                    still.tracksVelocity = false
                    let start = holdsWhereGrabbed ? model.library.panelPoint(of: value.startLocation) : nil
                    withTransaction(still) { model.dragItem(id, to: model.library.panelPoint(of: value.location), from: start) }
                }
                .onEnded { [model] value in
                    model.dropItem(at: model.library.panelPoint(of: value.location))
                }
        )
    }}
