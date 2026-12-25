import OpenspotCore
import SwiftUI

struct HubLayers: View {
    let model: SpotsModel

    var body: some View {
        let origin = model.hub.pane.panelOrigin
        ZStack(alignment: .topLeading) {
            if model.isMenuOpen {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture { model.leaveMenu() }
            }
            SpotMenuLayer(model: model, item: nil, fieldIsInSheet: false, home: .hub)
                .frame(width: SpotTokens.windowWidth, height: SpotTokens.sevenRowHeight)
                .offset(x: origin.x, y: origin.y)
            PanelOverlays(model: model, origin: origin, scale: model.hub.pane.scale)
            HubStoreAsk(model: model)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .ignoresSafeArea()
    }
}
