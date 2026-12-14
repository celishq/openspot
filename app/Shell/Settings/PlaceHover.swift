import OpenspotCore
import SwiftUI

struct PlaceHover: ViewModifier {
    let model: SpotsModel
    let place: SpotPlace?

    func body(content: Content) -> some View {
        content
            .contentShape(Rectangle())
            .onHover { [model, place] in model.pointPlace($0 ? place : nil) }
    }
}
