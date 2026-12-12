import OpenspotCore
import SwiftUI

struct HubCardLift: ViewModifier {
    let model: SpotsModel
    let id: String
    let size: SpotSize

    func body(content: Content) -> some View {
        content
            .modifier(HubLiftedSlot(hub: model.hub, id: id, shape: SpotRoundShape(SurfaceEdge(card: size))))
            .contentShape(Rectangle())
            .modifier(HubItemDrag(model: model, id: id))
    }
}
