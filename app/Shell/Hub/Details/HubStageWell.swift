import OpenspotCore
import SwiftUI

struct HubStageWell: ViewModifier {
    func body(content: Content) -> some View {
        content
            .environment(\.spotMaterial, .flat)
            .padding(SpotTokens.hubStageInset)
            .frame(maxWidth: .infinity)
            .background(SpotTheme.well, in: SpotRoundShape(radius: SpotTokens.pageTileRadius))
    }
}
