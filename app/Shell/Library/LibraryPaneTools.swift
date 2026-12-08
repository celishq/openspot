import OpenspotCore
import SwiftUI

struct LibraryPaneTools: ToolbarContent {
    let model: SpotsModel

    var body: some ToolbarContent {
        let columns = model.panel.columns
        ToolbarSpacer(.flexible)
        ToolbarItem {
            Menu {
                Picker("Columns", selection: Binding(get: { columns }, set: { model.set(columns: $0) })) {
                    ForEach(PanelLayout.widths, id: \.self) { Text("\($0) Columns").tag($0) }
                }
                .pickerStyle(.inline)
            } label: {
                Label("Panel", systemImage: "square.grid.3x1.below.line.grid.1x2")
            }
            .toolbarItemLeast()
            .help("Panel")
            .accessibilityLabel("Panel")
        }
        ToolbarItem {
            ManageIconButton(title: "Pack", symbol: "rectangle.compress.vertical", isOn: false) { model.packPanel() }
                .toolbarItemLeast()
        }
        ToolbarSpacer(.fixed)
        ToolbarItem { LibraryPaneToggle(model: model) }
    }
}
