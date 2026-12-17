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
            if !model.isLookShown, model.hub.pickedItem?.isYours == true {
                ToolbarItem {
                    HubPickedActions(model: model)
                }
            }
        }
    }
}
