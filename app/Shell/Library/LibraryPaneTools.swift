import OpenspotCore
import SwiftUI

struct LibraryPaneTools: View {
    let model: SpotsModel

    var body: some View {
        let columns = model.panel.columns
        HStack(spacing: 0) {
            ManageSwitch(title: "Columns", options: PanelLayout.widths.map { ("\($0) Columns", "\($0).circle", $0) }, selection: columns) {
                model.set(columns: $0)
            }
            ManageIconButton(title: "Pack", symbol: "square.grid.2x2", isOn: false) {
                model.packPanel()
            }
            LibraryPaneToggle(model: model)
        }
        .toolbarItemLeast()
    }
}
