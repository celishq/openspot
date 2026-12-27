import OpenspotCore
import SwiftUI

struct HubDetailsToolbar: ToolbarContent {
    let model: SpotsModel

    var body: some ToolbarContent {
        ToolbarItemGroup {
            HubHistoryButtons(model: model)
        }
        ToolbarItem {
            if let title = model.hub.toolbarTitle {
                PageToolbarTitle(title: title)
                    .fixedSize()
            }
        }
        .bare()
        SpotToolbarSpace()
        ToolbarItem {
            HubPageActions(model: model)
        }
    }
}
