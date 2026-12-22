import OpenspotCore
import SwiftUI

struct SpotGlassEffect<Edge: Shape>: ViewModifier {
    let isOn: Bool
    let shape: Edge
    var glass: Glass?
    @Environment(\.spotMaterial) private var material
    @Environment(\.colorScheme) private var scheme
    @Environment(\.spotWearsSkin) private var wearsSkin
    @Environment(\.spotSkinSpot) private var spot
    @Environment(\.spotSkinPart) private var part
    @Environment(\.spotSkinSize) private var size
    @Environment(\.spotSkinFrame) private var named
    @Environment(\.spotOwnColours) private var own
    @Environment(\.spotSkinTry) private var tried

    private var frame: LookFrame? {
        if let size { return .card(size) }
        if let named { return named }
        return spot.map { LookTarget($0).isCard } == true ? .sheet : nil
    }

    func body(content: Content) -> some View {
        let coat = wearsSkin && shape is any SpotSkinEdge ? tried?.worn ?? SpotSkinCoat.shared.worn(of: spot, on: frame) : nil
        switch material {
        case .glass:
            content
                .background {
                    if isOn, let coat, let edge = shape as? any SpotSkinEdge {
                        ZStack {
                            if let part { SpotSkinStickers(stickers: coat.skin.on(frame).stickers.filter { $0.part == part }, depth: .behind, room: edge.skinRect) }
                            SpotSkinSurface(coat: coat, edge: edge)
                            if part == .cards, spot != nil { SpotSkinPanelPeek(shape: shape) }
                            if let part {
                                SpotSkinStickers(stickers: coat.skin.on(frame).stickers.filter { $0.part == part }, depth: .inside, room: edge.skinRect)
                                    .modifier(SpotSkinUnder(skin: coat.skin))
                                    .clipShape(shape)
                            }
                        }
                    }
                }
                .overlay { if isOn, let coat, let part, (shape as? any SpotSkinEdge)?.skinRect == nil || part != .cards { SpotSkinStickers(stickers: coat.skin.on(frame).stickers.filter { $0.part == part }, depth: .front, room: (shape as? any SpotSkinEdge)?.skinRect) } }
                .glassEffect(isOn && coat?.hasSurface != true ? glass ?? SpotTheme.glassVariant.tint(SpotTheme.glassTint.color(in: scheme, own: own)) : .identity, in: shape)
        case .flat:
            content.overlay { shape.stroke(isOn ? SpotTheme.pictureRim : .clear, lineWidth: SpotTokens.pictureRimLine) }
        }
    }
}

extension View {
    func spotGlass(_ isOn: Bool = true, in shape: some Shape) -> some View {
        modifier(SpotGlassEffect(isOn: isOn, shape: shape))
    }

    func spotGlass(_ glass: Glass, in shape: some Shape) -> some View {
        modifier(SpotGlassEffect(isOn: true, shape: shape, glass: glass))
    }
}
