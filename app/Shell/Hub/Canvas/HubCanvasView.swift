import OpenspotCore
import SwiftUI

struct HubCanvasView: View {
    let model: SpotsModel
    let drawsGlass: Bool
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let hub = model.hub
        let canvas = hub.canvas
        let content = canvas.content
        let panel = SpotTokens.hubPanelSize
        let scale = hub.scale
        let framed = model.isLookShown ? model.lookCard.flatMap { model.entry($0) } : nil
        ScrollView(Self.axes(of: canvas)) {
            Color.clear
                .frame(width: content.width, height: content.height)
                .overlay(alignment: .topLeading) {
                    if model.hub.isFilled {
                        ZStack(alignment: .topLeading) {
                            SpotsView(model: model, drawsMenu: false, isLibrary: true)
                                .environment(\.spotDrawsGlass, drawsGlass)
                                .environment(\.spotWearsSkin, true)
                                .environment(\.spotStickerModel, model.isLookShown ? model : nil)
                                .animation(nil) { $0.spotShown(model.hubDock.showsCopy) }
                                .id(SpotLoadedTheme.shared.layout)
                            if model.isLookShown {
                                HubStickers(model: model, shelf: model.lookStudio.shelf)
                            }
                        }
                        .environment(\.colorScheme, model.isLookShown ? LookScheme.shared.colorScheme(over: colorScheme) : colorScheme)
                        .frame(width: panel.width, height: panel.height)
                        .animation(SpotMotion.zoom) { $0.scaleEffect(scale, anchor: .topLeading) }
                        .offset(x: SpotTokens.hubMargin, y: SpotTokens.hubTop)
                    }
                }
                .clipShape(Rectangle().inset(by: -SpotTokens.halo))
                .onGeometryChange(for: CGPoint.self, of: { $0.frame(in: .global).origin }) { [model] corner in
                    model.keepHubPanel(corner: CGPoint(x: corner.x + SpotTokens.hubMargin, y: corner.y + SpotTokens.hubTop))
                }
                .frame(minWidth: canvas.pane.width, minHeight: canvas.pane.height, alignment: .top)
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
        .spotShown(framed == nil)
        .allowsHitTesting(framed == nil)
        .overlay {
            if let framed {
                HubSpotFrames(model: model, entry: framed, width: canvas.pane.width)
                    .environment(\.spotDrawsGlass, drawsGlass)
                    .environment(\.spotWearsSkin, true)
                    .environment(\.spotStickerModel, model)
                    .environment(\.colorScheme, LookScheme.shared.colorScheme(over: colorScheme))
            }
        }
        .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { [model] in model.keepCanvas(pane: $0) }
        .gesture(MagnifyGesture().onEnded { [model] in
            guard abs($0.magnification - 1) > SpotTokens.hubPinchStep else { return }
            model.zoomCanvas(closer: $0.magnification > 1)
        })
    }

    private static func axes(of canvas: HubCanvas) -> Axis.Set {
        var axes: Axis.Set = []
        if canvas.scrollsAcross { axes.insert(.horizontal) }
        if canvas.scrollsDown { axes.insert(.vertical) }
        return axes
    }
}
