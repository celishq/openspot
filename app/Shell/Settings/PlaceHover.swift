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
            .padding(.vertical, SpotTokens.pageRowDivider)
            .contentShape(Rectangle())
            .onHover { [model, place] isOver in
                guard let place else { return }
                if isOver { model.pointPlace(place) } else { model.leavePlace(place) }
            }
            .padding(.vertical, -SpotTokens.pageRowDivider)
            .padding(.vertical, -SpotTokens.pageRowInset)
            .padding(.horizontal, -SpotTokens.pageRowInset)
    }
}
