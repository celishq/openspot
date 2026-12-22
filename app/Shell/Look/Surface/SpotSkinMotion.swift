import OpenspotCore
import SwiftUI

struct SpotSkinMotion<Look: View>: View {
    let hand: SpotSkinHand
    let skin: Skin
    @ViewBuilder let look: (SpotSkinPose) -> Look
    @Environment(\.spotIsShown) private var isShown
    @Environment(\.spotMoves) private var moves
    @Environment(\.spotViewPlace) private var place
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    var body: some View {
        let isPlaying = hand.isLive && !reducesMotion && place.plays(isShown: isShown, moves: moves)
        look(reducesMotion ? SpotSkinPose() : hand.pose)
            .background {
                TimelineView(.animation(paused: !isPlaying)) { time in
                    Color.clear.onChange(of: time.date) { hand.tick(time.date, skin: skin) }
                }
            }
    }
}
