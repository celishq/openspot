import OpenspotCore
import SwiftUI

struct SpotSkinPanelStickers: View {
    let depth: SkinSticker.Depth
    let isHidden: Bool

    var body: some View {
        if let skin = SpotSkinCoat.shared.worn?.skin, skin.stickers.contains(where: { $0.part == .panel }) {
            let room = SpotSkinPanel.size
            SpotSkinStickers(stickers: skin.stickers.filter { $0.part == .panel }, depth: depth)
                .modifier(SpotSkinUnder(skin: depth == .inside ? skin : nil))
                .frame(width: room.width, height: room.height)
                .offset(x: SpotTokens.halo, y: SpotTokens.halo)
                .spotShown(!isHidden)
                .allowsHitTesting(false)
        }
    }
}
