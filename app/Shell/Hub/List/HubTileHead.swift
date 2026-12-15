import OpenspotCore
import SwiftUI

struct HubTileHead: View {
    let model: SpotsModel
    let group: HubGroup
    let isFirst: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HubSectionHead(model: model, group: group, isFirst: isFirst)
            if group.state == .empty {
                StoreEmpty(model: model)
            } else if let state = group.state {
                HubStoreState(state: state)
            }
        }
        .environment(\.backgroundMaterial, nil)
    }
}
