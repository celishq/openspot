import OpenspotCore
import SwiftUI

struct TileStage: View {
    let card: TileCard
    let size: CGSize

    var body: some View {
        let fit = CardFit(size: card.size, onStage: size)
        ZStack {
            if let state = card.state {
                CardPreview(spot: card.spot, face: state.face, size: fit.size, scale: fit.scale, state: state, pictureTimes: card.times, isBare: card.isOffPanel)
                    .background {
                        if card.isOffPanel { SpotTheme.slotDash.dashedRing(of: SpotRoundShape(radius: fit.corner), width: SpotTokens.hubSlotRing, dash: SpotTokens.hubSlotDash) }
                    }
                    .opacity(card.isOff ? SpotTheme.hubOffCard : 1)
            }
        }
        .frame(width: size.width, height: size.height)
    }
}
