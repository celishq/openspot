import OpenspotCore
import SwiftUI

struct LibraryDetailsToolbar: ToolbarContent {
    let model: SpotsModel

    var body: some ToolbarContent {
        if model.library.isFilled {
            ToolbarItem(placement: .navigation) {
                LibraryTitle(model: model)
            }
            .sharedBackgroundVisibility(.hidden)
            ToolbarSpacer(.flexible)
            ToolbarItem {
                LibraryPickedActions(model: model)
            }
        }
    }
}
