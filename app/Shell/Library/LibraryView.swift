import AppKit
import OpenspotCore
import SwiftUI

struct LibraryView: View {
    let model: SpotsModel
    @State var wallpaper: CGImage?
    @State private var panelOrigin = SpotTokens.libraryPanelOrigin

    var body: some View {
        ZStack(alignment: .topLeading) {
            HStack(spacing: 0) {
                pane
                    .frame(width: SpotTokens.libraryPaneWidth)
                GeometryReader { box in
                    ManageView(model: model)
                        .frame(width: box.size.width, height: box.size.height)
                }
            }
            if model.isPanelInLibrary {
                SpotMenuLayer(model: model, item: nil, fieldIsInSheet: false)
                    .frame(width: SpotTokens.windowWidth, height: SpotTokens.windowHeight)
                    .offset(x: panelOrigin.x, y: panelOrigin.y)
                SpotCarriedCard(model: model, windowOrigin: panelOrigin)
                    .environment(\.spotIsShown, model.isShown)
                SpotTipView(model: model, windowOrigin: panelOrigin)
            }
            GeometryReader { box in
                SpotArrangePages(model: model, size: box.size)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .ignoresSafeArea()
        .id(SpotLoadedTheme.shared.layout)
        .task {
            guard wallpaper == nil, let screen = NSScreen.main else { return }
            wallpaper = await DesktopPicture.blurred(for: screen)
        }
    }

    private var pane: some View {
        let size = SpotTokens.libraryPanelSize
        return ScrollView {
            ZStack {
                if model.isPanelInLibrary {
                    SpotsView(model: model, drawsMenu: false)
                }
            }
            .frame(width: size.width, height: size.height)
            .onGeometryChange(for: CGPoint.self, of: { $0.frame(in: .global).origin }) { [model] corner in
                let origin = CGPoint(x: corner.x - SpotTokens.halo, y: corner.y - SpotTokens.halo)
                model.manage.keep(panelOrigin: origin)
                panelOrigin = origin
            }
            .padding(.horizontal, SpotTokens.manageMargin)
            .padding(.top, SpotTokens.manageToolbar)
            .padding(.bottom, SpotTokens.manageMargin)
        }
        .scrollIndicators(.automatic)
        .background { LibraryPaneGround(wallpaper: wallpaper) }
    }
}

private struct LibraryPaneGround: View {
    let wallpaper: CGImage?

    var body: some View {
        ZStack {
            SpotTheme.arrangeCover
            if let wallpaper {
                Color.clear
                    .overlay { Image(decorative: wallpaper, scale: 1).resizable().scaledToFill() }
                    .clipped()
            }
        }
        .allowsHitTesting(false)
    }
}
