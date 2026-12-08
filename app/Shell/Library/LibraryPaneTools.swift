import OpenspotCore
import SwiftUI

struct LibraryPaneTools: View {
    let model: SpotsModel

    var body: some View {
        let columns = model.panel.columns
        HStack(spacing: 0) {
            ForEach(PanelLayout.widths, id: \.self) { width in
                ManageIconButton(title: "\(width) Columns", symbol: "\(width).circle", isOn: width == columns) {
                    model.set(columns: width)
                }
            }
            ManageIconButton(title: "Pack", symbol: "square.grid.2x2", isOn: false) {
                model.packPanel()
            }
            LibraryPaneToggle(model: model)
        }
        .toolbarItemLeast()
    }
}
