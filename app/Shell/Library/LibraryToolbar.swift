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
                ToolbarItem {
                    Color.clear
                        .frame(width: SpotTokens.libraryActionsTrail)
                        .accessibilityHidden(true)
                }
                .sharedBackgroundVisibility(.hidden)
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
