import OpenspotCore
import SwiftUI

struct LibraryPaneTools: ToolbarContent {
    let model: SpotsModel

    var body: some ToolbarContent {
        if model.library.isPaneShown {
            ToolbarSpacer(.flexible)
            ToolbarItem {
                LibraryZoomMenu(model: model)
            }
            ToolbarItem {
                LibraryColumnsMenu(model: model)
            }
            ToolbarItem {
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
