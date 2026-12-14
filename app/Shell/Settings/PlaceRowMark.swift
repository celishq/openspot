import OpenspotCore
import SwiftUI

struct PlaceRowMark: ViewModifier {
    let session: HubSession
    let place: SpotPlace?

    func body(content: Content) -> some View {
        content.background {
            Color.accentColor.opacity(SpotTheme.settingsTarget)
                .padding(.vertical, -SpotTokens.pageRowInset)
                .padding(.horizontal, -SpotTokens.pageFormInset)
                .spotShown(place != nil && session.pointedRow == place)
        }
    }
}
