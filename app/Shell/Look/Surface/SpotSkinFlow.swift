import OpenspotCore
import SwiftUI

struct SpotSkinFlow<Look: View>: View {
    let skin: Skin
    @ViewBuilder let look: (Double) -> Look
    @Environment(\.spotIsShown) private var isShown
    @Environment(\.spotMoves) private var moves
    @Environment(\.spotViewPlace) private var place
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    var body: some View {
        let flows = !reducesMotion && place.plays(isShown: isShown, moves: moves)
        TimelineView(.animation(minimumInterval: MotionTokens.skinFlowStep, paused: !flows)) { time in
            look(SpotSkinFlowClock.shared.phase(at: time.date, flow: skin.flow))
        }
    }
}
