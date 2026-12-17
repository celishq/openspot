import OpenspotCore
import SwiftUI

struct SpotSkinStickers: View {
    let stickers: [SkinSticker]
    let depth: SkinSticker.Depth

    var body: some View {
        let shown = stickers.filter { $0.depth == depth && !$0.hidden }
        if !shown.isEmpty {
            GeometryReader { proxy in
                ForEach(shown) { sticker in
                    ForEach(sticker.places, id: \.isFlipped) { place in
                        SpotSkinStickerView(picture: sticker.picture)
                            .scaleEffect(x: place.isFlipped ? -1 : 1, y: 1)
                            .frame(width: sticker.size, height: sticker.size)
                            .rotationEffect(.degrees(sticker.turn(of: place)))
                            .opacity(sticker.opacity)
                            .position(sticker.center(of: place, in: proxy.size))
                    }
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}
