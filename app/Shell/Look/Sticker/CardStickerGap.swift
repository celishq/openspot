import OpenspotCore
import SwiftUI

struct CardStickerGap: View {
    let model: SpotsModel
    let id: String
    let frame: LookFrame
    let box: CGSize
    let scale: CGFloat

    var body: some View {
        Rectangle()
            .overlay(alignment: .topLeading) {
                if let sticker = picked {
                    ZStack(alignment: .topLeading) {
                        ForEach(sticker.places, id: \.isFlipped) { place in
                            SpotRoundShape(SurfaceEdge(radius: SpotTokens.skinsFrameCorner))
                                .frame(width: sticker.size, height: sticker.size)
                                .rotationEffect(.degrees(sticker.turn(of: place)))
                                .position(sticker.center(of: place, in: box))
                        }
                    }
                    .frame(width: box.width, height: box.height, alignment: .topLeading)
                    .scaleEffect(scale, anchor: .topLeading)
                    .offset(x: 2 * SpotTokens.pageLookRing, y: 2 * SpotTokens.pageLookRing)
                    .blendMode(.destinationOut)
                }
            }
            .compositingGroup()
    }

    private var picked: SkinSticker? {
        guard let id = model.lookSticker, let coat = SpotSkinCoat.shared.worn(of: self.id, on: frame) else { return nil }
        return coat.skin.on(frame).stickers.first { $0.id == id && $0.part == .cards && !$0.hidden }
    }
}
