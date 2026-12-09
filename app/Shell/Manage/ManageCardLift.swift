import OpenspotCore
import SwiftUI

struct ManageCardLift: ViewModifier {
    let model: SpotsModel
    let id: String
    let size: SpotSize

    func body(content: Content) -> some View {
        content
            .modifier(ManageLiftedSlot(manage: model.manage, id: id, shape: SpotRoundShape(SurfaceEdge(card: size))))
            .contentShape(Rectangle())
            .modifier(ManageItemDrag(model: model, id: id))
    }
}
