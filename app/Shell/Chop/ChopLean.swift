import OpenspotCore
import SwiftUI

struct ChopLean: ViewModifier {
    @Binding var lean: CGPoint
    let side: CGFloat
    let moves: Bool

    func body(content: Content) -> some View {
        content
            .rotation3DEffect(.degrees(lean.x * MotionTokens.cardTurn), axis: (x: 0, y: 1, z: 0), perspective: MotionTokens.cardPerspective)
            .rotation3DEffect(.degrees(-lean.y * MotionTokens.cardLean), axis: (x: 1, y: 0, z: 0), perspective: MotionTokens.cardPerspective)
            .frame(width: side, height: side)
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                guard moves else { return }
                switch phase {
                case .active(let at):
                    let next = CGPoint.lean(toward: at, side: side)
                    withAnimation(SpotMotion.press) { lean = next }
                case .ended: withAnimation(SpotMotion.move) { lean = .zero }
                }
            }
    }
}

extension View {
    func chopLean(_ lean: Binding<CGPoint>, side: CGFloat, moves: Bool = true) -> some View {
        modifier(ChopLean(lean: lean, side: side, moves: moves))
    }
}
