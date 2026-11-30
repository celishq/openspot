import OpenspotCore
import SwiftUI

struct ChopTile: View {
    let key: String
    let chop: Chop
    var flipsAlone = false
    var showsMark = true
    @State private var showsKey = false
    @State private var isHovered = false
    @State private var lean = CGPoint.zero
    @Environment(\.spotMoves) private var moves
    @Environment(\.spotIsShown) private var isShown

    var body: some View {
        let side = SpotTokens.chopTile
        ChopFlip(turn: showsKey ? 1 : 0, radius: SpotTokens.chopTileRadius, front: own(side: side), back: keyFace(side: side))
        .frame(width: side, height: side)
        .overlay(alignment: .bottomTrailing) { if showsMark { ChopMark(key: key, chop: chop, side: side, showsKey: showsKey) } }
        .rotation3DEffect(.degrees(lean.x * MotionTokens.cardTurn), axis: (x: 0, y: 1, z: 0), perspective: MotionTokens.cardPerspective)
        .rotation3DEffect(.degrees(-lean.y * MotionTokens.cardLean), axis: (x: 1, y: 0, z: 0), perspective: MotionTokens.cardPerspective)
        .contentShape(Rectangle())
        .onContinuousHover { phase in
            let hovers = if case .active = phase { true } else { false }
            if isHovered != hovers { isHovered = hovers }
            guard moves else { return }
            switch phase {
            case .active(let at):
                let next = CGPoint(x: min(max(at.x / side * 2 - 1, -1), 1), y: min(max(at.y / side * 2 - 1, -1), 1))
                withAnimation(SpotMotion.press) { lean = next }
            case .ended: withAnimation(SpotMotion.move) { lean = .zero }
            }
        }
        .task(id: flipsAlone && moves && isShown && !isHovered) {
            guard flipsAlone, moves, isShown, !isHovered else { return }
            while (try? await Task.sleep(for: .seconds(MotionTokens.chopFlipPause), tolerance: .seconds(MotionTokens.chopFlipTolerance))) != nil {
                withAnimation(SpotMotion.move) { showsKey.toggle() }
            }
        }
        .onTapGesture { withAnimation(SpotMotion.move) { showsKey.toggle() } }
        .accessibilityAddTraits(.isButton)
        .help(showsKey ? "Made from the key that signed this spot. Click to see the publisher's own mark." : "The publisher's own mark. Click to see the key's mark.")
    }

    private func own(side: CGFloat) -> some View {
        PublisherChop(key: key, chop: chop, side: side, showsSeal: false, tilts: false, light: lean)
            .frame(width: side, height: side)
    }

    private func keyFace(side: CGFloat) -> some View {
        let room = side * SpotTokens.chopTileEmblem
        return CardEmblem(dots: KeyLook(key: key).emblem).fill(SpotTheme.chopSealDot)
            .frame(width: room, height: room)
            .frame(width: side, height: side)
    }
}
