import OpenspotCore
import SwiftUI

struct ChopFlip<Front: View, Back: View>: View, @MainActor Animatable {
    var turn: Double
    let radius: CGFloat
    let front: Front
    let back: Back

    var animatableData: Double {
        get { turn }
        set { turn = newValue }
    }

    var body: some View {
        let showsBack = turn > SpotTokens.chopFlipSwitch
        let fill = min(max((turn - SpotTokens.chopFlipSwitch) / (1 - SpotTokens.chopFlipSwitch), 0), 1)
        let shape = SpotRoundShape(radius: radius)
        ZStack {
            front.opacity(showsBack ? MotionTokens.hiddenOpacity : 1)
            ZStack {
                shape.fill(SpotTheme.accent).opacity(fill)
                shape.strokeBorder(SpotTheme.chopTileRim.opacity(fill), lineWidth: SpotTokens.dividerHeight)
                back
            }
            .rotation3DEffect(.degrees(SpotTokens.chopHalfTurn), axis: (x: 0, y: 1, z: 0))
            .opacity(showsBack ? 1 : MotionTokens.hiddenOpacity)
        }
        .rotation3DEffect(.degrees(turn * SpotTokens.chopHalfTurn), axis: (x: 0, y: 1, z: 0), perspective: MotionTokens.cardPerspective)
    }
}
