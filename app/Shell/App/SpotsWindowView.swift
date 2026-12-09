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
                .scaleEffect(dock.isAtRest ? 1 : place.scale, anchor: .topLeading)
                .animation(nil) { $0.offset(x: origin.x, y: origin.y) }
                .offset(dock.isAtRest ? place.home : .zero)
                .clipShape(SpotClipShape(rect: clip(of: dock)))
                .animation(dock.fades ? SpotMotion.fade(isShown: dock.showsPanel) : nil) { $0.spotShown(dock.showsPanel) }
            SpotCarriedCard(model: model, windowOrigin: origin)
                .environment(\.spotIsShown, model.isShown)
            SpotTipView(model: model, windowOrigin: origin)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .id(SpotLoadedTheme.shared.layout)
    }

    private func clip(of dock: LibraryDock) -> CGRect {
        guard let clip = place.clip else { return SpotTokens.wholeClip }
        guard dock.isAtRest else { return clip }
        return CGRect(x: place.left + place.home.width, y: place.top + place.home.height, width: SpotTokens.windowWidth, height: SpotTokens.windowHeight)
    }
}
