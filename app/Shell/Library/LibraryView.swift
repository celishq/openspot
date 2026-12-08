import AppKit
import OpenspotCore
import SwiftUI

struct LibraryView: View {
    let model: SpotsModel
    @State var wallpaper: CGImage?

    var body: some View {
        let origin = SpotTokens.libraryPanelOrigin
        ZStack(alignment: .topLeading) {
            HStack(spacing: 0) {
                LibraryPaneGround(wallpaper: wallpaper)
                    .frame(width: SpotTokens.libraryPaneWidth)
                GeometryReader { box in
                    ManageView(model: model, origin: origin)
                        .frame(width: box.size.width, height: box.size.height)
                }
            }
            if model.arranging == .full {
                SpotsView(model: model)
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
        .id(SpotLoadedTheme.shared.layout)
        .task {
            guard wallpaper == nil, let screen = NSScreen.main else { return }
            wallpaper = await DesktopPicture.blurred(for: screen)
        }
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
