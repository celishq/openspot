import OpenspotCore
import SwiftUI

struct LibraryPaneTools: View {
    let model: SpotsModel

    var body: some View {
        HStack {
            LibraryZoomMenu(model: model)
            Spacer()
            LibraryColumnsMenu(model: model)
            Button { model.packPanel() } label: { Label("Pack", systemImage: "rectangle.compress.vertical") }
                .help("Pack")
                .accessibilityLabel("Pack")
        }
        .menuStyle(.button)
        .buttonStyle(.borderless)
        .labelStyle(.iconOnly)
        .fixedSize(horizontal: false, vertical: true)
        .padding(SpotTokens.settingsAccountInset)
    }
}
