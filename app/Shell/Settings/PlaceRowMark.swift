import OpenspotCore
import SwiftUI

struct PlaceRowMark: ViewModifier {
    let session: HubSession
    let place: SpotPlace?

    func body(content: Content) -> some View {
        content.background {
            SpotRoundShape(radius: SpotTokens.pagePlaceMarkRadius)
                .fill(SpotTheme.ink.opacity(SpotTheme.selectedFill))
                .padding(.horizontal, -SpotTokens.pagePlaceMarkBleed)
                .spotShown(place != nil && session.pointedRow == place)
        }
    }
}
