import OpenspotCore
import SwiftUI

struct LibraryTrailToolbar: ToolbarContent {
    let model: SpotsModel

    var body: some ToolbarContent {
        ToolbarItemGroup(placement: .navigation) {
            LibraryTrailButtons(model: model)
        }
        ToolbarSpacer(.fixed, placement: .navigation)
        ToolbarItem(placement: .navigation) {
            LibraryPickedName(model: model)
        }
        .sharedBackgroundVisibility(.hidden)
        ToolbarSpacer(.flexible)
        ToolbarItem(placement: .automatic) {
            LibraryPickedActions(model: model)
        }
    }
}
