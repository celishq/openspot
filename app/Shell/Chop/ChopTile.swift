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
        ChopTurn(key: key, chop: chop, side: side, showsKey: showsKey, light: lean, showsMark: showsMark)
        .chopLean($lean, side: side, moves: moves)
        .onHover { isHovered = $0 }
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
}
