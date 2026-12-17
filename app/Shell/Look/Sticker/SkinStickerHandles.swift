import OpenspotCore
import SwiftUI

struct SkinStickerHandles: View {
    let model: SpotsModel
    let shelf: SkinShelf
    let skin: Skin
    let part: SkinSticker.Part
    let card: SpotSize?
    let room: CGRect
    @State private var start: SkinSticker?

    var body: some View {
        let stickers = skin.on(card).stickers.filter { $0.part == part && !$0.hidden }
        ZStack(alignment: .topLeading) {
            ForEach(stickers) { sticker in
                ForEach(sticker.places, id: \.isFlipped) { place in
                    handle(sticker, at: place)
                }
            }
        }
        .frame(width: room.width, height: room.height, alignment: .topLeading)
        .offset(x: room.minX, y: room.minY)
        .background {
            if let picked = stickers.first(where: { $0.id == model.lookSticker }) {
                LookDeleteKey { remove(picked) }
                    .id(picked.id)
            }
        }
    }

    private func remove(_ sticker: SkinSticker) {
        guard var edited = shelf.skin, edited.folder == skin.folder else { return }
        edited.remove(sticker: sticker.id)
        model.pickSticker(nil, onCard: sticker.part == .cards)
        shelf.change(edited)
    }

    private func handle(_ sticker: SkinSticker, at place: SkinSticker.Place) -> some View {
        let isPicked = model.lookSticker == sticker.id
        return SpotRoundShape(SurfaceEdge(radius: SpotTokens.skinsFrameCorner))
            .stroke(isPicked ? SpotTheme.accent : .clear, lineWidth: SpotTokens.skinsFrameLine)
            .contentShape(Rectangle())
            .frame(width: sticker.size, height: sticker.size)
            .rotationEffect(.degrees(sticker.turn(of: place)))
            .position(sticker.center(of: place, in: room.size))
            .onTapGesture { model.pickSticker(sticker.id, onCard: part == .cards) }
            .gesture(move(sticker, from: place))
            .simultaneousGesture(size(sticker))
            .simultaneousGesture(turn(sticker))
            .accessibilityLabel(sticker.picture.deletingPathExtension().lastPathComponent)
            .accessibilityAddTraits(isPicked ? [.isButton, .isSelected] : .isButton)
    }

    private func move(_ sticker: SkinSticker, from place: SkinSticker.Place) -> some Gesture {
        DragGesture()
            .onChanged { value in
                let first = begin(sticker)
                fit(first.moved(by: value.translation, from: place, in: room.size))
            }
            .onEnded { _ in start = nil }
    }

    private func size(_ sticker: SkinSticker) -> some Gesture {
        MagnifyGesture()
            .onChanged { value in
                var next = begin(sticker)
                next.size *= value.magnification
                fit(next)
            }
            .onEnded { _ in start = nil }
    }

    private func turn(_ sticker: SkinSticker) -> some Gesture {
        RotateGesture()
            .onChanged { value in
                var next = begin(sticker)
                next.rotation += value.rotation.degrees
                fit(next)
            }
            .onEnded { _ in start = nil }
    }

    private func begin(_ sticker: SkinSticker) -> SkinSticker {
        if let start, start.id == sticker.id { return start }
        start = sticker
        if model.lookSticker != sticker.id { model.pickSticker(sticker.id, onCard: part == .cards) }
        return sticker
    }

    private func fit(_ next: SkinSticker) {
        guard var edited = shelf.skin, edited.folder == skin.folder else { return }
        edited.fit(next, on: card)
        shelf.change(edited)
    }
}
