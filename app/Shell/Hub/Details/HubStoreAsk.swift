import OpenspotCore
import SwiftUI

struct HubStoreAsk: View {
    let model: SpotsModel

    var body: some View {
        let store = model.hubStore
        let ask = store?.ask
        Color.clear
            .allowsHitTesting(false)
            .sheet(item: Binding(get: { ask }, set: { if $0 == nil { Task { store?.dismissAsk() } } })) { ask in
                if let store { StoreAskView(model: model, store: store, ask: ask) }
            }
    }
}
