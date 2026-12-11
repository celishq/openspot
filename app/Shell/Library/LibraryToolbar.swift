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
                    LibraryTabSegments(model: model)
                }
                .hidden(!model.library.isListShown)
                ToolbarSpacer(.flexible)
                ToolbarItem {
                    LibraryViewMenu(model: model)
                }
                .hidden(!model.library.isListShown)
            case .details:
                ToolbarItem(placement: .navigation) {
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
                if model.library.isPaneShown {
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
                }
                ToolbarItem {
                    LibraryPaneToggle(model: model)
                }
            }
        }
    }
}
