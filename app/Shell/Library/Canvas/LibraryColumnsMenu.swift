import OpenspotCore
import SwiftUI

struct LibraryColumnsMenu: View {
    let model: SpotsModel

    var body: some View {
        let columns = model.panel.columns
        Menu {
            Picker("Columns", selection: Binding(get: { columns }, set: { model.set(columns: $0) })) {
                ForEach(PanelLayout.widths, id: \.self) { Text("\($0) Columns").tag($0) }
            }
            .pickerStyle(.inline)
        } label: {
            LibraryFootButton(symbol: "square.grid.3x1.below.line.grid.1x2", isMenu: true)
        }
        .help("Panel")
        .accessibilityLabel("Panel")
    }
}
