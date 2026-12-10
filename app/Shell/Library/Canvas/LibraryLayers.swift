import OpenspotCore
import SwiftUI

struct LibraryLayers: View {
    let model: SpotsModel

    var body: some View {
        let origin = model.library.panelOrigin
        ZStack(alignment: .topLeading) {
            if model.isMenuOpen {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture { model.leaveMenu() }
            }
            SpotMenuLayer(model: model, item: nil, fieldIsInSheet: false)
                .frame(width: SpotTokens.windowWidth, height: SpotTokens.windowHeight)
                .offset(x: origin.x, y: origin.y)
            SpotCarriedCard(model: model, windowOrigin: origin, scale: model.library.scale)
                .environment(\.spotIsShown, model.isShown)
            SpotTipView(model: model, windowOrigin: origin, scale: model.library.scale)
            GeometryReader { box in
                LibraryStoreAsk(model: model, size: box.size)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .ignoresSafeArea()
    }
}
