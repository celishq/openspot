import OpenspotCore
import SwiftUI

struct LibraryPaneTools: ToolbarContent {
    let model: SpotsModel

    var body: some ToolbarContent {
        let columns = model.panel.columns
        let zoom = model.library.canvas.zoom
        if model.library.isPaneShown {
            ToolbarSpacer(.flexible)
            ToolbarItem {
                Menu {
                    Picker("Zoom", selection: Binding(get: { zoom }, set: { model.zoomCanvas($0) })) {
                        ForEach(LibraryZoom.allCases, id: \.self) { Text($0.name).tag($0) }
                    }
                    .pickerStyle(.inline)
                } label: {
                    Text(zoom.name)
                }
                .help("Zoom")
                .accessibilityLabel("Zoom")
            }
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
            ToolbarSpacer(.fixed)
        }
        ToolbarItem {
            let words = model.library.isPaneShown ? "Hide Panel" : "Show Panel"
            Button { model.togglePane() } label: { Label(words, systemImage: "sidebar.right") }
                .help(words)
                .accessibilityLabel(words)
        }
    }
}
