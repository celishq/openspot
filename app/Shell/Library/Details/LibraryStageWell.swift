import OpenspotCore
import SwiftUI

struct LibraryStageWell: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(SpotTokens.libraryStageInset)
            .frame(maxWidth: .infinity)
            .background(SpotTheme.well, in: SpotRoundShape(radius: SpotTokens.pageTileRadius))
    }
}
