import OpenspotCore
import SwiftUI

struct HubPaneStill: View {
    let model: SpotsModel

    var body: some View {
        if model.isPanelOverHub, case .taken(let still)? = model.hub.paneStill {
            Image(decorative: still, scale: 1)
                .resizable()
                .allowsHitTesting(false)
        }
    }
}
