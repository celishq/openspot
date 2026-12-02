import OpenspotCore
import SwiftUI

struct SpotPulse: ViewModifier {
    let isActive: Bool
    @State private var isLow = false
    @Environment(\.spotIsShown) private var isShown
    @Environment(\.spotMoves) private var moves

    func body(content: Content) -> some View {
        content
            .opacity(isLow ? MotionTokens.pulseDim : 1)
            .task(id: isActive && isShown && moves) {
                if isActive && isShown && moves {
                    withAnimation(SpotMotion.pulse) { isLow = true }
                } else {
                    withTransaction(Transaction(animation: nil)) { isLow = false }
                }
            }
    }
}
