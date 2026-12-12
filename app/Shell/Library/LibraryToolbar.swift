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
                ToolbarItem {
                    LibraryTabSegments(model: model)
                }
                ToolbarSpacer(.flexible)
                ToolbarItem {
                    LibraryViewMenu(model: model)
                }
            case .details:
                ToolbarItemGroup(placement: .navigation) {
                    LibraryTrailButtons(model: model)
                }
                ToolbarSpacer(.fixed, placement: .navigation)
                ToolbarItem(placement: .navigation) {
                    LibraryPickedName(model: model)
                }
                .sharedBackgroundVisibility(.hidden)
                ToolbarSpacer(.flexible)
                ToolbarItem {
                    LibraryPickedActions(model: model)
                }
            case .pane:
                ToolbarItem {
                    LibraryPaneToggle(model: model)
                }
            }
        }
    }
}
