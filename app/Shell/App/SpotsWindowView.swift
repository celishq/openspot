import OpenspotCore
import SwiftUI

struct SpotsWindowView: View {
    let model: SpotsModel
    let place: SpotsWindowPlace

    var body: some View {
        let origin = CGPoint(x: place.left, y: place.top)
        ZStack(alignment: .topLeading) {
            if model.arranging == .full, let screen = place.screen {
                SpotArrangeView(model: model, size: screen, windowOrigin: origin, glimpse: place.glimpse, desktop: place.desktop, soft: place.soft)
                    .transition(.opacity)
            }
            if !model.isPanelInLibrary {
                SpotsView(model: model)
                    .animation(nil) { $0.offset(x: origin.x, y: origin.y) }
                    .offset(model.arranging == .full ? .zero : place.home)
                SpotCarriedCard(model: model, windowOrigin: origin)
                    .environment(\.spotIsShown, model.isShown)
                SpotTipView(model: model, windowOrigin: origin)
            }
            if model.arranging == .full, let screen = place.screen {
                SpotArrangePages(model: model, size: screen)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .id(SpotLoadedTheme.shared.layout)
    }
}
