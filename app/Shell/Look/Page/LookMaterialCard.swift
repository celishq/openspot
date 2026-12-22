import OpenspotCore
import SwiftUI

struct LookMaterialCard: View {
    let skin: Skin
    let entry: SpotsModel.Entry
    let size: SpotSize
    let model: SpotsModel
    let isOwn: Bool
    var sweep = 0
    @State private var hand: SpotSkinHand
    @State private var picture: SpotSkinPicture?

    init(skin: Skin, entry: SpotsModel.Entry, size: SpotSize, model: SpotsModel, isOwn: Bool, sweep: Int = 0) {
        self.isOwn = isOwn
        self.sweep = sweep
        self.skin = skin
        self.entry = entry
        self.size = size
        self.model = model
        _hand = State(initialValue: SpotSkinHand(size: Self.card(of: size)))
        _picture = State(initialValue: Self.key(of: skin).flatMap { Self.kept[$0] })
    }

    private static let most = 4
    @MainActor private static var kept: [SkinAtlas.Key: SpotSkinPicture] = [:]

    static func warm(_ skin: Skin) async {
        for material in Skin.Material.allCases {
            var next = skin
            next.material = material
            guard let key = key(of: next), kept[key] == nil, let picture = await SpotSkinPictures.shared.picture(key) else { continue }
            keep(picture)
        }
    }

    private static func keep(_ picture: SpotSkinPicture) {
        if kept.count >= most, kept[picture.key] == nil, let old = kept.keys.first { kept[old] = nil }
        kept[picture.key] = picture
    }

    private static func key(of skin: Skin) -> SkinAtlas.Key? {
        skin.atlas(filling: SpotSkinCoat.fill(of: skin))
    }

    var body: some View {
        let card = Self.card(of: size)
        GeometryReader { space in
            let scale = min(SpotTokens.pageLookCardGrow, (space.size.width - 2 * SpotTokens.pageLookCardRoom) / card.width)
            stage(card)
                .scaleEffect(scale)
                .frame(width: space.size.width, height: space.size.height)
        }
        .aspectRatio((card.width + 2 * SpotTokens.pageLookCardRoom) / (card.height + 2 * SpotTokens.pageLookCardRoom), contentMode: .fit)
        .task(id: sweep) {
            guard sweep > 0 else { return }
            await stroke(across: card)
        }
        .task(id: key) {
            guard let key else { return picture = nil }
            if let kept = Self.kept[key] { return picture = kept }
            picture = await SpotSkinPictures.shared.picture(key)
            if let picture { Self.keep(picture) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(skin.material.lookTitle) on a card")
    }

    private func stage(_ card: CGSize) -> some View {
        SpotCardView(entry: entry, size: size, index: -1, isPressed: false, takesDrag: false, isDropTarget: false, model: model)
            .environment(\.spotWearsSkin, true)
            .environment(\.spotIsShown, true)
            .environment(\.spotSkinTry, SpotSkinTry(worn: SpotWornSkin(skin: plain, picture: picture.flatMap { $0.key == key ? $0 : nil }), hand: hand, isOwn: isOwn))
            .frame(width: card.width, height: card.height)
            .allowsHitTesting(false)
            .overlay {
                Color.clear
                    .contentShape(Rectangle())
                    .onContinuousHover { phase in
                        switch phase {
                        case .active(let point): hand.enter(point)
                        case .ended: hand.leave()
                        }
                    }
            }
    }

    private var plain: Skin {
        var plain = skin
        plain.stickers = []
        return plain
    }

    private func stroke(across card: CGSize) async {
        let steps = MotionTokens.skinSweepSteps
        let pause = Duration.seconds(MotionTokens.skinSweep / Double(steps))
        for step in 0...steps {
            let along = Double(step) / Double(steps)
            let sway = 0.5 + MotionTokens.skinSweepSway * sin(along * 2 * .pi)
            hand.enter(CGPoint(x: card.width * along, y: card.height * sway))
            do { try await Task.sleep(for: pause) } catch { return hand.leave() }
        }
        hand.leave()
    }

    private var key: SkinAtlas.Key? {
        Self.key(of: skin)
    }

    private static func card(of size: SpotSize) -> CGSize {
        CGSize(width: SpotTokens.width(columns: size.columns), height: SpotTokens.height(rows: size.rows))
    }
}
