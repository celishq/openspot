import OpenspotCore
import SwiftUI

struct LibraryListToolbar: ToolbarContent {
    let model: SpotsModel

    var body: some ToolbarContent {
        if model.library.isFilled {
            ToolbarItem {
                LibrarySideToggle(model: model, edge: .leading)
            }
            .sharedBackgroundVisibility(.hidden)
            ToolbarSpacer(.flexible)
            ToolbarSpacer(.fixed)
            ToolbarItemGroup {
                LibraryHistoryButtons(model: model)
            }
        }
    }
}
