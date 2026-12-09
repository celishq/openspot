import OpenspotCore
import SwiftUI

struct SpotsWindowView: View {
    let model: SpotsModel
    let place: SpotsWindowPlace

    var body: some View {
        let origin = CGPoint(x: place.left, y: place.top)
        ZStack(alignment: .topLeading) {
            SpotsView(model: model, drawsMenu: !model.libraryDock.isInLibrary)
                .animation(nil) { $0.offset(x: origin.x, y: origin.y) }
                .offset(model.libraryDock.isAtRest ? place.home : .zero)
                .spotShown(model.libraryDock.showsPanel)
            if model.libraryDock.isInLibrary {
                SpotMenuLayer(model: model, item: nil, fieldIsInSheet: false)
                    .frame(width: SpotTokens.windowWidth, height: SpotTokens.windowHeight)
                    .offset(x: origin.x, y: origin.y)
            }
            SpotCarriedCard(model: model, windowOrigin: origin)
                .environment(\.spotIsShown, model.isShown)
            SpotTipView(model: model, windowOrigin: origin)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .id(SpotLoadedTheme.shared.layout)
    }
}
