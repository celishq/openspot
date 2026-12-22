import OpenspotCore
import SwiftUI

struct LookStickerLayers: View {
    @State private var naming: String?
    let model: SpotsModel
    let shelf: ThemeShelf
    let spot: String?

    var body: some View {
        if let skin = worn {
            let frames = frames
            let framed = skin.framed(on: frames)
            if !framed.isEmpty {
                LookBlock(title: "On This Look") {
                    ForEach(framed) { placed in
                        LookStickerOpen(model: model, id: placed.sticker.id, frame: frames.count > 1 ? placed.frame : nil) { isOpen in
                            row(placed, of: skin, frames: frames, isOpen: isOpen)
                        }
                    }
                }
            }
        }
    }

    private var worn: Skin? {
        spot == nil ? shelf.panel : shelf.target.spot == LookTarget(spot).spot && (!shelf.follows || shelf.target.id != shelf.target.spot) ? shelf.skin : nil
    }

    private var frames: [LookFrame] {
        guard let spot, let id = LookTarget(spot).spot else { return [] }
        guard model.lookCard == id else { return model.visible.first { $0.id == id }.map { [.card($0.size)] } ?? [] }
        if id != spot { return model.lookFrame.map { [$0] } ?? [] }
        return model.lookFrames.filter { frame in LookTarget.card(id, on: frame).id.map { !shelf.own.contains($0) } != false }
    }

    private func row(_ placed: FramedSticker, of skin: Skin, frames: [LookFrame], isOpen: Bool) -> some View {
        let sticker = placed.sticker
        let name = sticker.picture.deletingPathExtension().lastPathComponent
        return VStack(alignment: .leading, spacing: SpotTokens.pageLookWords) {
            HStack(spacing: SpotTokens.pageRowGap) {
                SpotSkinStickerView(picture: sticker.picture)
                    .scaledToFit()
                    .frame(width: SpotTokens.pageLookPick, height: SpotTokens.pageLookPick)
                LookStickerName(name: name, isNaming: Binding(get: { naming == placed.id }, set: { naming = $0 ? placed.id : nil })) { rename(sticker, to: $0) }
                if frames.count > 1, let frame = placed.frame {
                    Text(frame.title)
                        .font(SpotType.pageLine)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: SpotTokens.pageRowGap)
                Image(systemName: isOpen ? "chevron.down" : "chevron.right")
                    .font(SpotType.pageChevron)
                    .foregroundStyle(.tertiary)
            }
            .frame(maxWidth: .infinity, minHeight: SpotTokens.skinsRow)
            .contentShape(Rectangle())
            .onTapGesture { toggle(placed, isOpen: isOpen) }
            .contextMenu {
                Button("Rename", systemImage: "character.cursor.ibeam") { naming = placed.id }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(name)
            .accessibilityAddTraits(isOpen ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction { toggle(placed, isOpen: isOpen) }
            .accessibilityAction(named: "Rename") { naming = placed.id }
            if isOpen {
                SkinsSlider(title: "Size", value: sticker.size, range: SkinSticker.sizes) { size in
                    change(placed, of: skin) { $0.size = size }
                }
                SkinsSlider(title: "Turn", value: sticker.rotation, range: SkinSticker.turns) { turn in
                    change(placed, of: skin) { $0.rotation = turn }
                }
                HStack(spacing: SpotTokens.skinsRowGap) {
                    Text("Layer")
                        .font(SpotType.pageLine)
                        .frame(width: SpotTokens.skinsTitleWidth, alignment: .leading)
                    Spacer()
                    Picker("Layer", selection: Binding(get: { sticker.depth }, set: { depth in change(placed, of: skin) { $0.depth = depth } })) {
                        ForEach(Self.depths(of: sticker.part), id: \.self) { depth in
                            Label(Self.title(of: depth, on: sticker.part), systemImage: Self.symbol(of: depth)).tag(depth)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .fixedSize()
                }
                .frame(minHeight: SpotTokens.skinsRow)
            }
        }
    }

    private func toggle(_ placed: FramedSticker, isOpen: Bool) {
        let sticker = placed.sticker
        guard !isOpen else { return model.pickSticker(nil, onCard: sticker.part == .cards) }
        if let frame = placed.frame, sticker.part == .cards { return model.pickSticker(sticker.id, on: frame) }
        model.pickSticker(sticker.id, onCard: sticker.part == .cards)
    }

    private func rename(_ sticker: SkinSticker, to name: String) {
        Task {
            guard let named = await shelf.rename(sticker: sticker.id, to: name), model.lookSticker == sticker.id else { return }
            model.pickSticker(named, onCard: sticker.part == .cards)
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
        case (.behind, .cards): "Under Spot"
        case (.inside, .panel): "Under Words"
        case (.inside, _): "Inside Spot"
        case (.front, .cards): "Over Spot"
        case (.behind, _): "Under Spots"
        case (.front, _): "Over Spots"
        }
    }

    private func change(_ placed: FramedSticker, of skin: Skin, _ work: (inout SkinSticker) -> Void) {
        guard var edited = shelf.skin, edited.isSame(as: skin) else { return }
        var next = placed.sticker
        work(&next)
        edited.fit(next, on: placed.frame)
        shelf.change(edited)
    }
}
