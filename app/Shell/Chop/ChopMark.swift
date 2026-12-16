import OpenspotCore
import SwiftUI

struct ChopMark: View {
    let key: String
    let chop: Chop
    let side: CGFloat
    let showsKey: Bool

    var body: some View {
        let mark = side * SpotTokens.chopMarkShare
        ZStack {
            shown(ChopKeyFace(key: key, side: mark), isShown: !showsKey)
            shown(ChopFace(key: key, chop: chop, side: mark), isShown: showsKey)
        }
        .offset(x: mark * SpotTokens.chopMarkReach, y: mark * SpotTokens.chopMarkReach)
        .allowsHitTesting(false)
    }

    private func shown(_ mark: some View, isShown: Bool) -> some View {
        mark.shadow(color: SpotTheme.chopShadow, radius: SpotTokens.chopMarkShadow, y: SpotTokens.chopMarkShadowDrop)
            .scaleEffect(isShown ? 1 : MotionTokens.chopMarkScale).spotShown(isShown)
    }
}
