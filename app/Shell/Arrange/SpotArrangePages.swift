import OpenspotCore
import SwiftUI

struct SpotArrangePages: View {
    let model: SpotsModel
    let size: CGSize

    var body: some View {
        ZStack {
            if let store = model.arrangeStore, let ask = store.ask {
                StoreAskView(store: store, ask: ask)
                    .background(SpotTheme.window, in: SpotRoundShape(radius: SpotTokens.arrangeRegionRadius))
                    .clipShape(SpotRoundShape(radius: SpotTokens.arrangeRegionRadius))
                    .transition(.opacity)
            }
        }
        .frame(width: size.width, height: size.height)
    }
}
