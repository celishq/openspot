import OpenspotCore
import SwiftUI

struct HubPanelPlaceholder: View {
    let model: SpotsModel

    var body: some View {
        if model.isPanelOverHub {
            VStack(spacing: SpotTokens.pageHeroGap) {
                Image(systemName: "macwindow")
                    .font(SpotType.pageEmptySymbol)
                Text("The Panel Is Open")
                    .font(SpotType.pageGroup)
            }
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .allowsHitTesting(false)
        }
    }
}
