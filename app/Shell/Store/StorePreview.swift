import OpenspotCore
import SwiftUI

struct StorePreview: View {
    let store: Store
    let model: SpotsModel
    let page: StorePage

    var body: some View {
        SampleStage(spot: page.spot, samples: page.samples, shown: store.shown, showSize: { store.show(size: $0) }, showSample: { store.show(sample: $0) }) { HubCardLift(model: model, id: page.id, size: $0) }
    }
}
