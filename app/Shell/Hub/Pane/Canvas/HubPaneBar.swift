import OpenspotCore
import SwiftUI

struct HubPaneBar: View {
    let model: SpotsModel

    var body: some View {
        HubFootBar {
            HubZoomMenu(model: model)
            Spacer(minLength: 0)
            HubColumnsMenu(model: model)
            Button { model.packPanel() } label: { HubFootLabel(symbol: "rectangle.compress.vertical") }
                .help("Pack")
                .accessibilityLabel("Pack")
        }
    }
}
