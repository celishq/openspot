import OpenspotCore
import SwiftUI

struct ManageItemDrag: ViewModifier {
    let model: SpotsModel
    let id: String
    let origin: CGPoint

    func body(content: Content) -> some View {
        content.highPriorityGesture(
            DragGesture(coordinateSpace: .global)
                .onChanged { [model, id, origin] value in
                    var still = Transaction()
                    still.tracksVelocity = false
                    withTransaction(still) { model.dragItem(id, to: CGPoint(x: value.location.x - origin.x, y: value.location.y - origin.y)) }
                }
                .onEnded { [model, origin] value in
                    model.dropItem(at: CGPoint(x: value.location.x - origin.x, y: value.location.y - origin.y))
                }
        )
    }
}
