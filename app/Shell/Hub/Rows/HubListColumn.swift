import OpenspotCore
import SwiftUI

struct HubListColumn: View {
    let model: SpotsModel

    var body: some View {
        HubList(model: model)
        .modifier(HubListDim(hub: model.hub))
        .modifier(HubStoreHold(model: model))
        .spotSoftTop()
        .spotBar(edge: .top) { HubTabSwitch(model: model) }
        .spotBar(edge: .bottom) { HubListBar(model: model) }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
