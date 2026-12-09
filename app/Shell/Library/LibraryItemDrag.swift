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
                    let start = holdsWhereGrabbed ? Self.onPanel(value.startLocation, in: model) : nil
                    withTransaction(still) { model.dragItem(id, to: Self.onPanel(value.location, in: model), from: start) }
                }
                .onEnded { [model] value in
                    model.dropItem(at: Self.onPanel(value.location, in: model))
                }
        )
    }

    private static func onPanel(_ point: CGPoint, in model: SpotsModel) -> CGPoint {
        let origin = model.library.panelOrigin
        return CGPoint(x: point.x - origin.x, y: point.y - origin.y)
    }
}
