import OpenspotCore
import SwiftUI

struct LibraryDetailsToolbar: ToolbarContent {
    let model: SpotsModel

    var body: some ToolbarContent {
        if model.library.isFilled {
            ToolbarSpacer(.flexible)
            ToolbarItem {
                LibraryPickedActions(model: model)
            }
        }
    }
}
