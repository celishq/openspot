import OpenspotCore
import SwiftUI

struct HubListColumn: View {
    let model: SpotsModel

    var body: some View {
        HubList(model: model)
        .modifier(HubListDim(hub: model.hub))
        .modifier(HubStoreHold(model: model))
        .scrollEdgeEffectStyle(.soft, for: .top)
        .safeAreaBar(edge: .top) { HubTabSwitch(model: model) }
        .safeAreaBar(edge: .bottom) { HubListBar(model: model) }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
