import OpenspotCore
import SwiftUI

struct LibraryPaneTools: ToolbarContent {
    let model: SpotsModel

    var body: some ToolbarContent {
        if model.library.isPaneShown {
            ToolbarSpacer(.flexible)
            ToolbarItem {
                HStack {
                    LibraryZoomMenu(model: model)
                    LibraryColumnsMenu(model: model)
                    Button { model.packPanel() } label: { Label("Pack", systemImage: "rectangle.compress.vertical") }
                        .help("Pack")
                        .accessibilityLabel("Pack")
                }
                .labelStyle(.iconOnly)
            }
            ToolbarSpacer(.fixed)
        }
        ToolbarItem {
            LibraryPaneToggle(model: model)
        }
    }
}
