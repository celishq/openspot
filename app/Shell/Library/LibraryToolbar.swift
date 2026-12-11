import OpenspotCore
import SwiftUI

struct LibraryToolbar: ToolbarContent {
    let model: SpotsModel
    let column: LibraryColumn

    var body: some ToolbarContent {
        if model.library.isFilled {
            switch column {
            case .list:
                ToolbarItem(placement: .navigation) {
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
                ToolbarSpacer(.flexible)
                ToolbarItem {
                    LibraryZoomMenu(model: model)
                }
                ToolbarSpacer(.fixed)
                ToolbarItemGroup {
                    LibraryColumnsMenu(model: model)
                    Button { model.packPanel() } label: { Label("Pack", systemImage: "rectangle.compress.vertical") }
                        .help("Pack")
                        .accessibilityLabel("Pack")
                }
                ToolbarSpacer(.fixed)
                ToolbarItem {
                    LibraryPaneToggle(model: model)
                }
            }
        }
    }
}
