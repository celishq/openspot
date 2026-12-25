import OpenspotCore
import SwiftUI

struct HubListToolbar: ToolbarContent {
    let model: SpotsModel

    var body: some ToolbarContent {
        ToolbarItem {
            HubSideToggle(model: model, edge: .leading)
        }
        .sharedBackgroundVisibility(.hidden)
    }
}
