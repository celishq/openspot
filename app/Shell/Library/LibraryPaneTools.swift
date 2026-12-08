import OpenspotCore
import SwiftUI

struct LibraryPaneTools: ToolbarContent {
    let model: SpotsModel

    var body: some ToolbarContent {
        let columns = model.panel.columns
        ToolbarSpacer(.flexible)
        ToolbarItem {
            Picker("Columns", selection: Binding(get: { columns }, set: { model.set(columns: $0) })) {
                ForEach(PanelLayout.widths, id: \.self) { Text("\($0) Columns").tag($0) }
            }
            .pickerStyle(.menu)
            .labelsHidden()
            .fixedSize()
        }
        ToolbarItem {
            ManageIconButton(title: "Pack", symbol: "square.grid.2x2", isOn: false) {
                model.packPanel()
            }
            .toolbarItemLeast()
        }
        ToolbarSpacer(.fixed)
        ToolbarItem { LibraryPaneToggle(model: model) }
    }
}
