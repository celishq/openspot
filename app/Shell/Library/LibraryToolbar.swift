import OpenspotCore
import SwiftUI

struct LibraryToolbar: ToolbarContent {
    let model: SpotsModel
    let column: LibraryColumn

    var body: some ToolbarContent {
        if model.library.isFilled {
            switch column {
            case .list:
                ToolbarItem {
                    LibraryListToggle(model: model)
                }
                .sharedBackgroundVisibility(.hidden)
                ToolbarSpacer(.flexible)
                ToolbarSpacer(.fixed)
                ToolbarItemGroup {
                    LibraryTrailButtons(model: model)
                }
            case .details:
                ToolbarItem(placement: .navigation) {
                    LibraryTitle(model: model)
                }
                .sharedBackgroundVisibility(.hidden)
                ToolbarSpacer(.flexible)
                ToolbarItem {
                    LibraryPickedActions(model: model)
                }
            case .pane:
                ToolbarSpacer(.flexible)
                ToolbarItem {
                    LibraryPaneToggle(model: model)
                }
            }
        }
    }
}
