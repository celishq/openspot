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
                .scaleEffect(dock.isHeadingHome ? 1 : place.scale, anchor: .topLeading)
                .animation(nil) { $0.offset(x: origin.x, y: origin.y) }
                .modifier(SpotDockFlight(progress: dock.isHeadingHome ? 0 : 1, home: place.home, homeClip: homeClip, paneClip: place.clip))
                .animation(dock.fades ? SpotMotion.fade(isShown: dock.showsPanel) : nil) { $0.spotShown(dock.showsPanel) }
            PanelOverlays(model: model, origin: origin)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .id(SpotLoadedTheme.shared.layout)
    }

    private var homeClip: CGRect {
        CGRect(x: place.left + place.home.width, y: place.top + place.home.height, width: SpotTokens.windowWidth, height: SpotTokens.windowHeight)
    }
}
