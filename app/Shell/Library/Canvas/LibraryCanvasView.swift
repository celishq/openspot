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
        ScrollView(Self.axes(of: canvas)) {
            Color.clear
                .frame(width: content.width, height: content.height)
                .overlay(alignment: .topLeading) {
                    if model.library.isFilled {
                        SpotsView(model: model, drawsMenu: false)
                            .environment(\.spotDrawsGlass, drawsGlass)
                            .animation(nil) { $0.spotShown(model.libraryDock.showsCopy) }
                            .frame(width: panel.width, height: panel.height)
                            .animation(SpotMotion.zoom) { $0.scaleEffect(scale, anchor: .topLeading) }
                            .offset(x: SpotTokens.libraryMargin, y: SpotTokens.libraryTop)
                    }
                }
                .clipShape(Rectangle().inset(by: -SpotTokens.halo))
                .onGeometryChange(for: CGPoint.self, of: { $0.frame(in: .global).origin }) { [model] corner in
                    model.keepLibraryPanel(corner: CGPoint(x: corner.x + SpotTokens.libraryMargin, y: corner.y + SpotTokens.libraryTop))
                }
                .frame(minWidth: canvas.pane.width, minHeight: canvas.pane.height, alignment: .top)
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
        .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { [model] in model.keepCanvas(pane: $0) }
        .gesture(MagnifyGesture().onEnded { [model] in
            guard abs($0.magnification - 1) > SpotTokens.libraryPinchStep else { return }
            model.zoomCanvas(closer: $0.magnification > 1)
        })
    }

    private static func axes(of canvas: LibraryCanvas) -> Axis.Set {
        var axes: Axis.Set = []
        if canvas.scrollsAcross { axes.insert(.horizontal) }
        if canvas.scrollsDown { axes.insert(.vertical) }
        return axes
    }
}
