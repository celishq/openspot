import OpenspotCore
import SwiftUI

struct OpenItRow: ViewModifier {
    let model: SpotsModel
    let place: SpotPlace?

    func body(content: Content) -> some View {
        content
            .padding(SpotTokens.pageRowInset)
            .background {
                SpotTheme.ink.opacity(SpotTheme.hover)
                    .spotShown(place != nil && model.hub.session.pointedPlace?.place == place)
            }
            .padding(.vertical, SpotTokens.pageRowDivider)
            .contentShape(Rectangle())
            .onHover { [model, place] isOver in
                guard let place else { return }
                if isOver { model.pointPlace(place) } else { model.leavePlace(place) }
            }
            .padding(.vertical, -SpotTokens.pageRowDivider)
            .padding(-SpotTokens.pageRowInset)
    }
}
