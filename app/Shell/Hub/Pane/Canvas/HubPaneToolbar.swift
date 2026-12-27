import OpenspotCore
import SwiftUI

struct HubPaneToolbar: ToolbarContent {
    let model: SpotsModel

    var body: some ToolbarContent {
        SpotToolbarSpace()
        ToolbarItem {
            HubSideToggle(model: model, edge: .trailing)
        }
        .bare()
    }
}
