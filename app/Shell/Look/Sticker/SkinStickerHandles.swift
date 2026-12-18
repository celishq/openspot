import OpenspotCore
import SwiftUI

struct SkinStickerHandles: View {
    let model: SpotsModel
    let shelf: SkinShelf
    let skin: Skin
    let part: SkinSticker.Part
    let frame: LookFrame?
    let room: CGRect
    @State private var start: SkinSticker?

    var body: some View {
        let stickers = skin.on(frame).stickers.filter { $0.part == part && !$0.hidden }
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
        edited.remove(sticker: sticker.id, on: frame, of: model.lookFrames)
        model.pickSticker(nil, onCard: sticker.part == .cards)
        shelf.change(edited)
    }

    private func handle(_ sticker: SkinSticker, at place: SkinSticker.Place) -> some View {
        let isPicked = model.lookSticker == sticker.id
        return SpotRoundShape(SurfaceEdge(radius: SpotTokens.skinsFrameCorner))
            .stroke(isPicked ? SpotTheme.accent : .clear, lineWidth: SpotTokens.skinsFrameLine)
            .mask { closeGap }
            .contentShape(Rectangle())
            .frame(width: sticker.size, height: sticker.size)
            .overlay(alignment: .topTrailing) {
                if isPicked { close(sticker, turn: sticker.turn(of: place)) }
            }
            .rotationEffect(.degrees(sticker.turn(of: place)))
            .position(sticker.center(of: place, in: room.size))
            .onTapGesture { model.pickSticker(sticker.id, onCard: part == .cards) }
            .gesture(move(sticker, from: place))
            .simultaneousGesture(size(sticker))
            .simultaneousGesture(turn(sticker))
            .accessibilityLabel(sticker.picture.deletingPathExtension().lastPathComponent)
            .accessibilityAddTraits(isPicked ? [.isButton, .isSelected] : .isButton)
    }

    private var closeGap: some View {
        Rectangle()
            .overlay(alignment: .topTrailing) {
                Circle()
                    .frame(width: SpotTokens.skinsCloseSide, height: SpotTokens.skinsCloseSide)
                    .offset(x: SpotTokens.skinsCloseSide / 2, y: -SpotTokens.skinsCloseSide / 2)
                    .blendMode(.destinationOut)
            }
            .compositingGroup()
    }

    private func close(_ sticker: SkinSticker, turn: Double) -> some View {
        Button { remove(sticker) } label: {
            Image(systemName: "xmark.circle.fill")
                .resizable()
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(.secondary)
                .frame(width: SpotTokens.skinsCloseSide, height: SpotTokens.skinsCloseSide)
        }
        .buttonStyle(.plain)
        .rotationEffect(.degrees(-turn))
        .offset(x: SpotTokens.skinsCloseSide / 2, y: -SpotTokens.skinsCloseSide / 2)
        .help(frame.map { "Remove the sticker from \($0.title)" } ?? "Remove the sticker")
        .accessibilityLabel("Remove sticker")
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
        edited.fit(next, on: frame)
        shelf.change(edited)
    }
}
