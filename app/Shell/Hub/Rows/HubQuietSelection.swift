import OpenspotCore
import SwiftUI

struct HubQuietSelection: View {
    var body: some View {
        SpotTheme.settingsQuietSelection
            .clipShape(SpotRoundShape(radius: SpotTokens.hubRowPadding))
            .padding(.horizontal, SpotTokens.hubSelectionInset)
    }
}
