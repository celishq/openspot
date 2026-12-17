import OpenspotCore
import SwiftUI

struct LookStickerLayers: View {
    @State private var cutting: String?
    let model: SpotsModel
    let shelf: SkinShelf
    let spot: String?

    var body: some View {
        if let skin = worn {
            let stickers = skin.on(card).stickers
            if !stickers.isEmpty {
                LookBlock(title: "On This Look") {
                    ForEach(stickers) { sticker in
                        LookStickerOpen(model: model, id: sticker.id) { isOpen in row(sticker, of: skin, isOpen: isOpen) }
                    }
                }
            }
        }
    }

    private var worn: Skin? {
        spot == nil ? shelf.panel : shelf.target == LookTarget(spot) && !shelf.follows ? shelf.skin : nil
    }

    private var card: SpotSize? {
        spot.flatMap { id in model.lookCard == id ? model.lookSize : model.visible.first { $0.id == id }?.size }
    }

    private func row(_ sticker: SkinSticker, of skin: Skin, isOpen: Bool) -> some View {
        VStack(alignment: .leading, spacing: SpotTokens.pageLookWords) {
            Button {
                model.pickSticker(isOpen ? nil : sticker.id, onCard: sticker.part == .cards)
            } label: {
                HStack(spacing: SpotTokens.pageRowGap) {
                    SpotSkinStickerView(picture: sticker.picture)
                        .scaledToFit()
                        .frame(width: SpotTokens.pageLookPick, height: SpotTokens.pageLookPick)
                    Text(sticker.picture.deletingPathExtension().lastPathComponent)
                        .font(SpotType.pageLine)
                        .lineLimit(1)
                    Spacer(minLength: SpotTokens.pageRowGap)
                    Image(systemName: isOpen ? "chevron.down" : "chevron.right")
                        .font(SpotType.pageChevron)
                        .foregroundStyle(.tertiary)
                }
                .frame(maxWidth: .infinity, minHeight: SpotTokens.skinsRow)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isOpen ? [.isButton, .isSelected] : .isButton)
            .overlay(alignment: .trailing) {
                if isOpen {
                    Button { remove(sticker, of: skin) } label: {
                        Image(systemName: "trash")
                            .foregroundStyle(.secondary)
                            .frame(width: SpotTokens.lookMoreSide, height: SpotTokens.lookMoreSide)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(.trailing, SpotTokens.lookMoreSide)
                    .help("Remove \(sticker.picture.deletingPathExtension().lastPathComponent)")
                    .accessibilityLabel("Remove sticker")
                }
            }
            if isOpen {
                SkinsSlider(title: "Size", value: sticker.size, range: SkinSticker.sizes) { size in
                    change(sticker, of: skin) { $0.size = size }
                }
                SkinsSlider(title: "Turn", value: sticker.rotation, range: SkinSticker.turns) { turn in
                    change(sticker, of: skin) { $0.rotation = turn }
                }
                HStack(spacing: SpotTokens.skinsRowGap) {
                    Text("Layer")
                        .font(SpotType.pageLine)
                        .frame(width: SpotTokens.skinsTitleWidth, alignment: .leading)
                    Spacer()
                    Picker("Layer", selection: Binding(get: { sticker.depth }, set: { depth in change(sticker, of: skin) { $0.depth = depth } })) {
                        ForEach(Self.depths(of: sticker.part), id: \.self) { depth in
                            Label(Self.title(of: depth, on: sticker.part), systemImage: Self.symbol(of: depth)).tag(depth)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .fixedSize()
                }
                .frame(minHeight: SpotTokens.skinsRow)
                Divider()
                    .padding(.vertical, SpotTokens.pageLookWords)
                Text("Sticker tools")
                    .font(SpotType.pageLine)
                    .foregroundStyle(.secondary)
                LookTool(title: "Remove background", detail: "Make the area around the sticker transparent", symbol: "wand.and.stars", isWorking: cutting == sticker.id) {
                    guard !shelf.isReading else { return }
                    cutting = sticker.id
                    Task {
                        _ = await shelf.cutBackground(of: sticker.id)
                        cutting = nil
                    }
                }
                .help("Remove the background, and keep only the subject")
            }
        }
    }

    private static func depths(of part: SkinSticker.Part) -> [SkinSticker.Depth] {
        part == .cards || part == .panel ? [.behind, .inside, .front] : [.behind, .front]
    }

    private static func symbol(of depth: SkinSticker.Depth) -> String {
        switch depth {
        case .behind: "square.2.layers.3d.bottom.filled"
        case .inside: "square.3.layers.3d.middle.filled"
        case .front: "square.2.layers.3d.top.filled"
        }
    }

    private static func title(of depth: SkinSticker.Depth, on part: SkinSticker.Part) -> String {
        switch (depth, part) {
        case (.behind, .cards): "Under Picture"
        case (.inside, .panel): "Under Words"
        case (.inside, _): "Over Picture"
        case (.front, .cards): "Over Words"
        case (.behind, _): "Under Spots"
        case (.front, _): "Over Spots"
        }
    }

    private func change(_ sticker: SkinSticker, of skin: Skin, _ work: (inout SkinSticker) -> Void) {
        guard var edited = shelf.skin, edited.folder == skin.folder else { return }
        var next = sticker
        work(&next)
        edited.fit(next, on: card)
        shelf.change(edited)
    }

    private func remove(_ sticker: SkinSticker, of skin: Skin) {
        guard var edited = shelf.skin, edited.folder == skin.folder else { return }
        edited.remove(sticker: sticker.id)
        model.pickSticker(nil, onCard: sticker.part == .cards)
        shelf.change(edited)
    }
}
