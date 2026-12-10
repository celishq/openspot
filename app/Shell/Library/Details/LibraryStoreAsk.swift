import OpenspotCore
import SwiftUI

struct LibraryStoreAsk: View {
    let model: SpotsModel
    let size: CGSize

    var body: some View {
        ZStack {
            if let store = model.libraryStore, let ask = store.ask {
                StoreAskView(store: store, ask: ask)
                    .background(SpotTheme.window, in: SpotRoundShape(radius: SpotTokens.arrangeRegionRadius))
                    .clipShape(SpotRoundShape(radius: SpotTokens.arrangeRegionRadius))
                    .transition(.opacity)
            }
        }
        .frame(width: size.width, height: size.height)
    }
}
