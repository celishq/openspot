import OpenspotCore
import SwiftUI

struct ManageStageWell: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(SpotTokens.manageMargin)
            .frame(maxWidth: .infinity)
            .background(SpotTheme.well, in: SpotRoundShape(radius: SpotTokens.pageTileRadius))
    }
}
