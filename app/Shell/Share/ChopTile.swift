import OpenspotCore
import SwiftUI

struct ChopTile: View {
    let key: String
    let chop: Chop
    var flipsAlone = false
    var showsMark = true
    var side = SpotTokens.chopTile
    var isOwn = false
    @State private var showsKey = false
    @State private var isHovered = false
    @State private var lean = CGPoint.zero
    @Environment(\.spotMoves) private var moves
    @Environment(\.spotIsShown) private var isShown

    var body: some View {
        ChopFlip(turn: showsKey ? 1 : 0, radius: SpotTokens.chopRadius(side: side), front: own(side: side), back: ChopKeyEmblem(key: key, side: side).frame(width: side, height: side))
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
                let next = CardTilt.pointer(at: at, side: side)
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
        .help(help)
    }

    private var help: String {
        switch (isOwn, showsKey) {
        case (true, true): "The mark made from your key. Click to see your own chop."
        case (true, false): "Your own chop. Click to see the mark made from your key."
        case (false, true): "Made from the key that signed this spot. Click to see the publisher's own mark."
        case (false, false): "The publisher's own mark. Click to see the key's mark."
        }
    }

    private func own(side: CGFloat) -> some View {
        ChopFace(key: key, chop: chop, side: side, showsSeal: false, tilts: false, light: lean)
            .frame(width: side, height: side)
    }
}
