import OpenspotCore
import SwiftUI

struct LibraryCardLift: ViewModifier {
    let model: SpotsModel
    let id: String
    let size: SpotSize

    func body(content: Content) -> some View {
        content
            .modifier(LibraryLiftedSlot(library: model.library, id: id, shape: SpotRoundShape(SurfaceEdge(card: size))))
            .contentShape(Rectangle())
            .modifier(LibraryItemDrag(model: model, id: id))
    }
}
