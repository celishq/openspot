import OpenspotCore
import SwiftUI

struct SkinStickerHandles: View {
    let model: SpotsModel
    let shelf: ThemeShelf
    let skin: Skin
    let part: SkinSticker.Part
    let frame: LookFrame?
    let room: CGRect
    var reach: CGFloat?
    let picked: String?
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
            if let picked = stickers.first(where: { $0.id == picked }) {
                ZStack {
                    LookDeleteKey { remove(picked) }
                    LookArrowKeys { [id = picked.id] step in nudge(id, by: step) }
                    LookOutsideClick { [id = picked.id] point, shown in release(id, at: point, in: shown) }
                        .offset(x: room.minX, y: room.minY)
                }
                .id(picked.id)
            }
        }
    }

    private func release(_ id: String, at point: CGPoint, in shown: CGRect) -> Bool {
        guard model.hub.place.view.contains(point), let stickers = shelf.skin?.on(frame).stickers.filter({ $0.part == part && !$0.hidden }) else { return false }
        let scale = shown.width / max(room.width, 1)
        guard scale > 0 else { return false }
        let inside = CGPoint(x: (point.x - shown.minX) / scale, y: (point.y - shown.minY) / scale)
        let held = stickers.filter { sticker in
            let corner = sticker.id == id ? SpotTokens.skinsCloseSide / 2 : 0
            return sticker.places.contains { sticker.holds(inside, at: $0, in: room.size, corner: corner) }
        }
        guard !held.contains(where: { $0.id == id }) else { return false }
        model.pickSticker(nil, onCard: part == .cards)
        return part == .cards && held.isEmpty && shown.contains(point)
    }

    private func remove(_ sticker: SkinSticker) {
        guard var edited = shelf.skin, edited.isSame(as: skin) else { return }
        edited.remove(sticker: sticker.id, on: frame, of: model.lookFrames)
        model.pickSticker(nil, onCard: sticker.part == .cards)
        shelf.change(edited)
    }

    private func handle(_ sticker: SkinSticker, at place: SkinSticker.Place) -> some View {
        let isPicked = picked == sticker.id
        return SpotRoundShape(SurfaceEdge(radius: SpotTokens.skinsFrameCorner))
            .strokeBorder(isPicked ? SpotTheme.accent : .clear, lineWidth: SpotTokens.skinsFrameLine)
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
                .symbolRenderingMode(.palette)
                .foregroundStyle(SpotTheme.skinInk, SpotTheme.skinsClose)
                .frame(width: SpotTokens.skinsCloseSide, height: SpotTokens.skinsCloseSide)
                .overlay { Circle().strokeBorder(SpotTheme.skinInk, lineWidth: SpotTokens.skinsCloseRim) }
                .shadow(color: SpotTheme.skinWordsShadow, radius: SpotTokens.skinsFrameShadow)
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
                fit(first.moved(by: value.translation, from: place, in: room.size, reach: reach))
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
        if picked != sticker.id { model.pickSticker(sticker.id, onCard: part == .cards) }
        return sticker
    }

    private func nudge(_ id: String, by step: CGSize) {
        guard let now = shelf.skin?.on(frame).stickers.first(where: { $0.id == id }) else { return }
        fit(now.moved(by: step, from: now.places[0], in: room.size, reach: reach))
    }

    private func fit(_ next: SkinSticker) {
        guard var edited = shelf.skin, edited.isSame(as: skin) else { return }
        edited.fit(next, on: frame)
        shelf.change(edited)
    }
}
