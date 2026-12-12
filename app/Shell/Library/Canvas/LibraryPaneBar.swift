import OpenspotCore
import SwiftUI

struct LibraryPaneBar: View {
    let model: SpotsModel

    var body: some View {
        HStack {
            LibraryZoomMenu(model: model)
            Spacer(minLength: 0)
            LibraryColumnsMenu(model: model)
            Button { model.packPanel() } label: { LibraryFootButton(symbol: "rectangle.compress.vertical") }
                .help("Pack")
                .accessibilityLabel("Pack")
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(.plain)
        .padding(SpotTokens.settingsAccountInset)
    }
}
