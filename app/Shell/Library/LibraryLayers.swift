import OpenspotCore
import SwiftUI

struct LibraryLayers: View {
    let model: SpotsModel
    let drawsPanel: Bool

    var body: some View {
        let origin = model.manage.panelOrigin
        ZStack(alignment: .topLeading) {
            if model.isMenuOpen {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture { model.leaveMenu() }
            }
            if drawsPanel, model.libraryDock == .docked {
                SpotMenuLayer(model: model, item: nil, fieldIsInSheet: false)
                    .frame(width: SpotTokens.windowWidth, height: SpotTokens.windowHeight)
                    .offset(x: origin.x, y: origin.y)
                SpotCarriedCard(model: model, windowOrigin: origin)
                    .environment(\.spotIsShown, model.isShown)
                SpotTipView(model: model, windowOrigin: origin)
            }
            GeometryReader { box in
                SpotArrangePages(model: model, size: box.size)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .ignoresSafeArea()
    }
}
