import OpenspotCore
import SwiftUI

struct HubStoreAsk: View {
    let model: SpotsModel

    var body: some View {
        ZStack {
            if let store = model.hubStore, let ask = store.ask {
                StoreAskView(store: store, ask: ask)
                    .background(SpotTheme.window, in: SpotRoundShape(radius: SpotTokens.arrangeRegionRadius))
                    .clipShape(SpotRoundShape(radius: SpotTokens.arrangeRegionRadius))
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
