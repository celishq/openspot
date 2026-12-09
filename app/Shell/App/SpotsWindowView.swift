import OpenspotCore
import SwiftUI

struct SpotsWindowView: View {
    let model: SpotsModel
    let place: SpotsWindowPlace

    var body: some View {
        let origin = CGPoint(x: place.left, y: place.top)
        let dock = model.libraryDock
        ZStack(alignment: .topLeading) {
            SpotsView(model: model)
                .animation(nil) { $0.offset(x: origin.x, y: origin.y) }
                .offset(dock.isAtRest ? place.home : .zero)
                .animation(dock.fades ? SpotMotion.fade(isShown: dock.showsPanel) : nil) { $0.spotShown(dock.showsPanel) }
            SpotCarriedCard(model: model, windowOrigin: origin)
                .environment(\.spotIsShown, model.isShown)
            SpotTipView(model: model, windowOrigin: origin)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .id(SpotLoadedTheme.shared.layout)
    }
}
