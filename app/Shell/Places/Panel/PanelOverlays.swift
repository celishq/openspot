import OpenspotCore
import SwiftUI

struct PanelOverlays: View {
    let model: SpotsModel
    let origin: CGPoint
    var scale: CGFloat = 1

    var body: some View {
        SpotCarriedCard(model: model, windowOrigin: origin, scale: scale)
            .environment(\.spotIsShown, model.isShown)
        SpotTipView(model: model, windowOrigin: origin, scale: scale)
    }
}
