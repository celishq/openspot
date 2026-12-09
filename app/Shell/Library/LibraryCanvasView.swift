import OpenspotCore
import SwiftUI

struct LibraryCanvasView: View {
    let model: SpotsModel
    let drawsGlass: Bool

    var body: some View {
        let library = model.library
        let canvas = library.canvas
        let content = canvas.content
        let panel = SpotTokens.libraryPanelSize
        let scale = library.scale
        ScrollView([.horizontal, .vertical]) {
            Color.clear
                .frame(width: content.width, height: content.height)
                .overlay(alignment: .topLeading) {
                    SpotsView(model: model, drawsMenu: false)
                        .environment(\.spotDrawsGlass, drawsGlass)
                        .animation(nil) { $0.spotShown(model.libraryDock.showsCopy) }
                        .frame(width: panel.width, height: panel.height)
                        .scaleEffect(scale, anchor: .topLeading)
                        .offset(x: SpotTokens.libraryMargin, y: SpotTokens.libraryMargin)
                }
                .clipped()
                .onGeometryChange(for: CGPoint.self, of: { $0.frame(in: .global).origin }) { [model] corner in
                    model.keepLibraryPanel(corner: CGPoint(x: corner.x + SpotTokens.libraryMargin, y: corner.y + SpotTokens.libraryMargin))
                }
                .frame(minWidth: canvas.pane.width, minHeight: canvas.pane.height, alignment: .top)
        }
        .scrollBounceBehavior(.basedOnSize, axes: [.horizontal, .vertical])
        .onGeometryChange(for: CGSize.self, of: \.size) { [model] in model.keepCanvas(pane: $0) }
    }
}
