import OpenspotCore
import SwiftUI

struct HubStoreStanding: View {
    let model: SpotsModel
    let item: HubListItem

    var body: some View {
        if item.own?.publishState != nil || item.removalRight != nil {
            Section {
                LabeledContent("In the Store") {
                    VStack(alignment: .trailing, spacing: SpotTokens.pageTitleGap) {
                        if let state = item.own?.publishState {
                            Text(state.title)
                            if let reason = state.reason {
                                Text(reason)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        if let right = item.removalRight {
                            HubRemoveButton(model: model, item: item, right: right)
                        }
                    }
                }
            }
        }
    }
}
