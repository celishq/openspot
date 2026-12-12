import OpenspotCore
import SwiftUI

struct LibraryPaneToolbar: ToolbarContent {
    let model: SpotsModel

    var body: some ToolbarContent {
        if model.library.isFilled {
            ToolbarSpacer(.flexible)
            ToolbarItem {
                LibrarySideToggle(model: model, edge: .trailing)
            }
            .sharedBackgroundVisibility(.hidden)
        }
    }
}
