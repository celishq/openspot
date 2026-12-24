import OpenspotCore
import SwiftUI

struct HubStoreStanding: View {
    let model: SpotsModel
    let item: HubListItem

    var body: some View {
        if item.publishState != nil || item.storeRemoval != nil {
            Section {
                LabeledContent("In the Store") {
                    VStack(alignment: .trailing, spacing: SpotTokens.pageTitleGap) {
                        if let state = item.publishState {
                            Text(state.title)
                            if let reason = state.reason {
                                Text(reason)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        if let reach = item.storeRemoval {
                            HubRemoveButton(model: model, item: item, reach: reach)
                        }
                    }
                }
            }
        }
    }
}
