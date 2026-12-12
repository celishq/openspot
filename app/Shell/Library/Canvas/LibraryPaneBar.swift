import OpenspotCore
import SwiftUI

struct LibraryPaneBar: View {
    let model: SpotsModel

    var body: some View {
        LibraryFootBar {
            LibraryZoomMenu(model: model)
            Spacer(minLength: 0)
            LibraryColumnsMenu(model: model)
            Button { model.packPanel() } label: { LibraryFootLabel(symbol: "rectangle.compress.vertical") }
                .help("Pack")
                .accessibilityLabel("Pack")
        }
    }
}
