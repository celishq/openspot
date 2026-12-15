import OpenspotCore
import SwiftUI

struct HubListColumn: View {
    let model: SpotsModel

    var body: some View {
        ZStack {
            switch model.hub.shownLayout {
            case .icon:
                HubGrid(model: model)
            case .list:
                HubList(model: model)
            }
        }
        .modifier(HubStoreHold(model: model))
        .scrollEdgeEffectStyle(.soft, for: .top)
        .safeAreaBar(edge: .top) { HubTabSwitch(model: model) }
        .safeAreaBar(edge: .bottom) { HubListBar(model: model) }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { HubListGround().ignoresSafeArea() }
    }
}
