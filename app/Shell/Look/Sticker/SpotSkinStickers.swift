import OpenspotCore
import SwiftUI

struct SpotSkinStickers: View {
    let stickers: [SkinSticker]
    let depth: SkinSticker.Depth
    var room: CGRect?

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
                            .position(center(of: sticker, at: place, in: proxy.size))
                    }
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    private func center(of sticker: SkinSticker, at place: SkinSticker.Place, in size: CGSize) -> CGPoint {
        guard let room else { return sticker.center(of: place, in: size) }
        let point = sticker.center(of: place, in: room.size)
        return CGPoint(x: room.minX + point.x, y: room.minY + point.y)
    }
}
