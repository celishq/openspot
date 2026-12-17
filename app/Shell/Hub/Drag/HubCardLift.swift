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
            .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { [model, id] rect in
                model.hub.keep(detailsCard: id, at: rect)
            }
            .modifier(HubItemDrag(model: model, id: id))
    }
}
