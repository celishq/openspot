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
                        .transaction { $0.animation = nil }
                }
                .hidden(!model.library.isListShown)
                ToolbarSpacer(.flexible)
                ToolbarItem {
                    LibraryViewMenu(model: model)
                        .transaction { $0.animation = nil }
                }
                .hidden(!model.library.isListShown)
            case .details:
                ToolbarItemGroup(placement: .navigation) {
                    LibraryTrailButtons(model: model)
                        .transaction { $0.animation = nil }
                }
                ToolbarSpacer(.fixed, placement: .navigation)
                ToolbarItem(placement: .navigation) {
                    LibraryPickedName(model: model)
                        .transaction { $0.animation = nil }
                }
                .sharedBackgroundVisibility(.hidden)
                ToolbarSpacer(.flexible)
                ToolbarItem {
                    LibraryPickedActions(model: model)
                        .transaction { $0.animation = nil }
                }
            case .pane:
                if model.library.isPaneShown {
                    ToolbarSpacer(.flexible)
                    ToolbarItem {
                        LibraryZoomMenu(model: model)
                            .transaction { $0.animation = nil }
                    }
                    ToolbarSpacer(.fixed)
                    ToolbarItemGroup {
                        Group {
                            LibraryColumnsMenu(model: model)
                            Button { model.packPanel() } label: { Label("Pack", systemImage: "rectangle.compress.vertical") }
                                .help("Pack")
                                .accessibilityLabel("Pack")
                        }
                        .transaction { $0.animation = nil }
                    }
                    ToolbarSpacer(.fixed)
                }
                ToolbarItem {
                    LibraryPaneToggle(model: model)
                        .transaction { $0.animation = nil }
                }
            }
        }
    }
}
