import OpenspotCore
import SwiftUI

struct LibraryPaneTools: View {
    let model: SpotsModel

    var body: some View {
        HStack {
            SpotSegments("Columns", selection: Binding(get: { model.panel.columns }, set: { model.set(columns: $0) }), options: PanelLayout.widths.map { ("\($0)", $0) })
            Spacer()
            SpotRoundButton(icon: .symbol("rectangle.compress.vertical"), label: "Pack", look: .bare) { model.packPanel() }
                .spotGlass(in: Circle())
                .help("Pack")
        }
        .padding(.horizontal, SpotTokens.libraryMargin)
        .padding(.vertical, SpotTokens.libraryRowPadding)
    }
}
