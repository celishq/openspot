import OpenspotCore
import SwiftUI

struct TileStage: View {
    let card: TileCard
    let size: CGSize

    var body: some View {
        let fit = CardFit(size: card.size, tileWidth: size.width)
        ZStack {
            if let state = card.state {
                switch card.standing {
                case .onPanel, nil:
                    preview(of: state, at: fit)
                case .offPanel:
                    preview(of: state, at: fit, isBare: true)
                        .background { SpotTheme.slotDash.dashedRing(of: SpotRoundShape(radius: fit.corner), width: SpotTokens.hubSlotRing, dash: SpotTokens.hubSlotDash) }
                case .noCard:
                    preview(of: state, at: fit, isBare: true)
                case .off:
                    preview(of: state, at: fit)
                        .opacity(SpotTheme.hubOffCard)
                }
            }
        }
        .frame(width: size.width, height: size.height)
    }

    private func preview(of state: SpotState, at fit: CardFit, isBare: Bool = false) -> CardPreview {
        CardPreview(spot: card.spot, face: state.face, size: fit.size, scale: fit.scale, state: state, pictureTimes: card.times, isBare: isBare)
    }
}
