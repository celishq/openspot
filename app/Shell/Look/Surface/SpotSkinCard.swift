import OpenspotCore
import SwiftUI

struct SpotSkinCard: ViewModifier {
    let id: String
    let size: SpotSize
    let isPressed: Bool
    @State private var hand: SpotSkinHand?
    @Environment(\.spotSkinTry) private var tried

    func body(content: Content) -> some View {
        let worn = tried?.worn ?? SpotSkinCoat.shared.worn(of: id)
        let moves = worn.map { $0.hasSurface && $0.skin.material != .flat } ?? false
        content
            .modifier(SpotSkinScheme(own: tried.map(\.own) ?? SpotSkinCoat.shared.own(of: id).map { $0?.lying(on: SpotSkinCoat.shared.worn) }))
            .environment(\.spotSkinRole, .card)
            .environment(\.spotSkinSpot, id)
            .environment(\.spotSkinPart, .cards)
            .environment(\.spotSkinSize, size)
            .environment(\.spotSkinSeed, Skin.seed(of: id, span: SpotTokens.skinSeedSpan))
            .environment(\.spotSkinHand, moves ? tried?.hand ?? hand : nil)
            .onChange(of: isPressed) { hand?.press(isPressed) }
            .onChange(of: moves, initial: true) { take(moves) }
            .onChange(of: size) { take(moves) }
            .onDisappear { take(false) }
            .onAppear { take(moves) }
    }

    private func take(_ moves: Bool) {
        if let hand { SpotSkinHands.shared.drop(hand, of: id) }
        guard moves, tried == nil else { return hand = nil }
        let made = SpotSkinHand(size: CGSize(width: SpotTokens.width(columns: size.columns), height: SpotTokens.height(rows: size.rows)))
        hand = made
        SpotSkinHands.shared.hold(made, of: id)
    }
}
