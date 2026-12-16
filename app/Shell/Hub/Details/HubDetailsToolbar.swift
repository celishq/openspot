import OpenspotCore
import SwiftUI

struct HubDetailsToolbar: ToolbarContent {
    let model: SpotsModel

    var body: some ToolbarContent {
        if model.hub.isFilled {
            ToolbarItemGroup {
                HubHistoryButtons(model: model)
            }
            ToolbarSpacer(.flexible)
            ToolbarItem {
                HubPickedActions(model: model)
            }
        }
    }
}
