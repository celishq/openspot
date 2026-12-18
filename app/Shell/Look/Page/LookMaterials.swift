import OpenspotCore
import SwiftUI

struct LookMaterials: View {
    let shelf: SkinShelf
    let model: SpotsModel
    let card: String?
    let ensure: () async -> Void
    @Binding var isTouching: Bool
    @State private var sweep = 0

    private static let rows: [Skin.Material: [(number: Skin.Number, shows: Bool)]] = [
        .flat: [],
        .soft: [(.fluffiness, false), (.density, false), (.shape, false), (.touch, true)],
        .hard: [(.chips, false), (.depth, false), (.light, true)],
        .liquid: [(.waviness, false), (.thickness, false), (.ripples, true), (.flow, false)]
    ]

    var body: some View {
        let chosen = shelf.skin?.material ?? .flat
        let rows = Self.rows[chosen] ?? []
        VStack(alignment: .leading, spacing: SpotTokens.pageLookBlockGap) {
            LookBlock {
                if let small = smallCard {
                    let skin = shelf.skin ?? Self.bare
                    let choices = Skin.Material.allCases.map { material in
                        LookMaterialChoice(skin: Self.wearing(material, on: skin), entry: small.entry, size: small.size, model: model, isOwn: card != nil, isChosen: material == chosen, sweep: material == chosen ? sweep : 0) { choose(material) }
                            .frame(minWidth: SpotTokens.width(columns: small.size.columns) * SpotTokens.pageLookChoiceLeast)
                    }
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .top, spacing: SpotTokens.pageRowGap) {
                            ForEach(choices.indices, id: \.self) { choices[$0] }
                        }
                        Grid(horizontalSpacing: SpotTokens.pageRowGap, verticalSpacing: SpotTokens.pageRowGap) {
                            GridRow { choices[0]; choices[1] }
                            GridRow { choices[2]; choices[3] }
                        }
                    }
                }
                sliders(rows.filter { !$0.shows })
            }
            let pointer = rows.filter(\.shows)
            if !pointer.isEmpty {
                LookBlock(title: "Pointer") {
                    sliders(pointer)
                }
            }
            if !rows.isEmpty {
                HStack {
                    Spacer()
                    Button("Reset Adjustments", systemImage: "arrow.counterclockwise") { Task { await shelf.reset() } }
                        .buttonStyle(.link)
                }
            }
        }
    }

    private func sliders(_ rows: [(number: Skin.Number, shows: Bool)]) -> some View {
        ForEach(rows, id: \.number) { row in
            SkinsSlider(title: row.number.lookTitle, value: shelf.skin?[row.number] ?? row.number.standard, range: row.number.range, change: { value in change { $0[row.number] = value } }) { isEditing in
                if row.shows { isTouching = isEditing }
                if !isEditing { sweep += 1 }
            }
        }
    }

    private static func wearing(_ material: Skin.Material, on skin: Skin) -> Skin {
        var next = skin
        next.material = material
        return next
    }

    private static let bare = Skin(stickersIn: FileManager.default.temporaryDirectory)

    private var smallCard: (entry: SpotsModel.Entry, size: SpotSize)? {
        let placements = model.placements.filter { model.visible.indices.contains($0.index) && (card == nil || model.visible[$0.index].id == card.flatMap { LookTarget($0).spot }) }
        let shipped = placements.filter { model.visible[$0.index].spot.isBuiltIn || model.folder.isCore(model.visible[$0.index].spot) }
        let placement = (shipped.isEmpty ? placements : shipped).min { $0.size.columns * $0.size.rows < $1.size.columns * $1.size.rows }
        return placement.map { (model.visible[$0.index], $0.size) }
    }

    private func choose(_ material: Skin.Material) {
        guard !shelf.isReading else { return }
        Task {
            guard let card else {
                await ensure()
                return change { $0.material = material }
            }
            await model.lookStudio.material(of: LookTarget(card), to: material)
        }
    }

    private func change(_ work: (inout Skin) -> Void) {
        guard var skin = shelf.skin else { return }
        work(&skin)
        shelf.change(skin)
    }
}

extension Skin.Material {
    var lookTitle: String {
        switch self {
        case .flat: "None"
        case .soft: "Soft"
        case .hard: "Hard"
        case .liquid: "Liquid"
        }
    }

    var symbol: String {
        switch self {
        case .flat: "square.dashed"
        case .soft: "cloud"
        case .hard: "mountain.2"
        case .liquid: "drop"
        }
    }
}

extension Skin.Number {
    var lookTitle: String {
        switch self {
        case .shape: "Strands"
        case .touch: "Response"
        case .depth: "Bevel"
        case .light: "Shine"
        case .colour: "Saturation"
        default: rawValue.capitalized
        }
    }
}
