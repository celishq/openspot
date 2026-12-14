import OpenspotCore
import SwiftUI

struct PlaceRowMark: ViewModifier {
    let session: HubSession
    let place: SpotPlace?

    func body(content: Content) -> some View {
        content.background {
            SpotTheme.ink.opacity(SpotTheme.hover)
                .spotShown(place != nil && session.pointedPlace?.place == place)
        }
    }
}
