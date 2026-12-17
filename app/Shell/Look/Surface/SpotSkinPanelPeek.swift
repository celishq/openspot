import OpenspotCore
import SwiftUI

struct SpotSkinPanelPeek<Edge: Shape>: View {
    let shape: Edge

    var body: some View {
        if let skin = SpotSkinCoat.shared.worn?.skin, skin.stickers.contains(where: { $0.part == .panel && $0.depth == .inside && !$0.hidden }) {
            GeometryReader { proxy in
                let corner = proxy.frame(in: .named(SpotsView.windowSpace)).origin
                let room = SpotSkinPanel.size
                SpotSkinStickers(stickers: skin.stickers.filter { $0.part == .panel }, depth: .inside)
                    .frame(width: room.width, height: room.height)
                    .offset(x: SpotTokens.halo - corner.x, y: SpotTokens.halo - corner.y)
            }
            .clipShape(shape)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}
