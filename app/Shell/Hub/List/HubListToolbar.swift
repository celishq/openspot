import OpenspotCore
import SwiftUI

struct HubListToolbar: ToolbarContent {
    let model: SpotsModel

    var body: some ToolbarContent {
        if model.hub.isFilled {
            ToolbarItem {
                HubSideToggle(model: model, edge: .leading)
            }
            .sharedBackgroundVisibility(.hidden)
            ToolbarSpacer(.flexible)
            ToolbarSpacer(.fixed)
            ToolbarItemGroup {
                HubHistoryButtons(model: model)
            }
        }
    }
}
