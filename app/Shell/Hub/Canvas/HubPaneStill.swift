import OpenspotCore
import SwiftUI

struct HubPaneStill: View {
    let model: SpotsModel

    var body: some View {
        if model.isPanelOverHub {
            if let still = model.hub.paneStill {
                Image(decorative: still, scale: 1)
                    .resizable()
                    .allowsHitTesting(false)
            } else {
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
}
