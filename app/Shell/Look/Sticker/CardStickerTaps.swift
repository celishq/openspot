import OpenspotCore
import SwiftUI

struct CardStickerTaps: View {
    let model: SpotsModel
    let id: String
    let frame: LookFrame
    let room: CGRect

    var body: some View {
        if model.lookCard == id, model.lookFrame != frame, let coat = SpotSkinCoat.shared.worn(of: id, on: frame) {
            ZStack(alignment: .topLeading) {
                ForEach(coat.skin.on(frame).stickers.filter { $0.part == .cards && !$0.hidden }) { sticker in
                    ForEach(sticker.places, id: \.isFlipped) { place in
                        Color.clear
                            .contentShape(Rectangle())
                            .frame(width: sticker.size, height: sticker.size)
                            .rotationEffect(.degrees(sticker.turn(of: place)))
                            .position(sticker.center(of: place, in: room.size))
                            .onTapGesture { model.pickSticker(sticker.id, on: frame) }
                            .accessibilityLabel(sticker.picture.deletingPathExtension().lastPathComponent)
                            .accessibilityAddTraits(.isButton)
                    }
                }
            }
            .frame(width: room.width, height: room.height, alignment: .topLeading)
            .offset(x: room.minX, y: room.minY)
        }
    }
}
