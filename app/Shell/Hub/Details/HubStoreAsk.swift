import OpenspotCore
import SwiftUI

struct HubStoreAsk: View {
    let model: SpotsModel

    var body: some View {
        let store = model.hubStore
        let ask = store?.ask
        Color.clear
            .allowsHitTesting(false)
            .alert(
                ask.map(StoreAskView.title) ?? "",
                isPresented: Binding(get: { ask != nil }, set: { if !$0 { Task { store?.dismissAsk() } } }),
                presenting: ask
            ) { ask in
                if let store { StoreAskView(model: model, store: store, ask: ask) }
            } message: { ask in
                Text(StoreAskView.message(ask))
            }
    }
}
