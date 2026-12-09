import OpenspotCore
import SwiftUI

struct LibraryPaneTools: ToolbarContent {
    let model: SpotsModel

    var body: some ToolbarContent {
        let columns = model.panel.columns
        let isShown = model.manage.isPaneShown
        ToolbarSpacer(.flexible)
        if isShown {
            ToolbarItem {
                Menu {
                    Picker("Columns", selection: Binding(get: { columns }, set: { model.set(columns: $0) })) {
                        ForEach(PanelLayout.widths, id: \.self) { Text("\($0) Columns").tag($0) }
                    }
                    .pickerStyle(.inline)
                } label: {
                    Label("Panel", systemImage: "square.grid.3x1.below.line.grid.1x2")
                }
                .help("Panel")
                .accessibilityLabel("Panel")
            }
            ToolbarItem {
                Button { model.packPanel() } label: { Label("Pack", systemImage: "rectangle.compress.vertical") }
                    .help("Pack")
                    .accessibilityLabel("Pack")
            }
        }
        ToolbarSpacer(.fixed)
        ToolbarItem { LibraryPaneToggle(model: model) }
    }
}
