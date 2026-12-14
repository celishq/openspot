import OpenspotCore
import SwiftUI

struct HubPaneToolbar: ToolbarContent {
    let model: SpotsModel

    var body: some ToolbarContent {
        if model.hub.isFilled {
            ToolbarSpacer(.flexible)
            ToolbarItem {
                HubSideToggle(model: model, edge: .trailing)
            }
            .sharedBackgroundVisibility(.hidden)
        }
    }
}
