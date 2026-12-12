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
                .hidden(!model.library.areListToolsShown)
                ToolbarSpacer(.flexible)
                ToolbarItem {
                    LibraryViewMenu(model: model)
                }
                .hidden(!model.library.areListToolsShown)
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
                    .hidden(!model.library.arePaneToolsShown)
                ToolbarItem {
                    LibraryZoomMenu(model: model)
                }
                .hidden(!model.library.arePaneToolsShown)
                ToolbarSpacer(.fixed)
                    .hidden(!model.library.arePaneToolsShown)
                ToolbarItemGroup {
                    LibraryColumnsMenu(model: model)
                    Button { model.packPanel() } label: { Label("Pack", systemImage: "rectangle.compress.vertical") }
                        .help("Pack")
                        .accessibilityLabel("Pack")
                }
                .hidden(!model.library.arePaneToolsShown)
                ToolbarSpacer(.fixed)
                    .hidden(!model.library.arePaneToolsShown)
                ToolbarItem {
                    LibraryPaneToggle(model: model)
                }
            }
        }
    }
}
