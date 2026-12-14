import OpenspotCore
import SwiftUI

struct PlaceHover: ViewModifier {
    let model: SpotsModel
    let place: SpotPlace?

    func body(content: Content) -> some View {
        content
            .padding(.vertical, SpotTokens.pageRowInset)
            .padding(.horizontal, SpotTokens.pageRowInset)
            .modifier(PlaceRowMark(session: model.hub.session, place: place))
            .contentShape(Rectangle())
            .onHover { [model, place] in model.pointPlace($0 ? place : nil) }
            .padding(.vertical, -SpotTokens.pageRowInset)
            .padding(.horizontal, -SpotTokens.pageRowInset)
    }
}
