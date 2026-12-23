import OpenspotCore
import SwiftUI

struct TileStage: View {
    let model: SpotsModel
    let card: TileCard
    let size: CGSize

    var body: some View {
        if let fit = card.size.map({ CardFit(size: $0, onStage: size) }) {
            face(of: fit)
                .frame(width: fit.rect.width, height: fit.rect.height)
                .frame(width: size.width, height: size.height)
        } else {
            HubItemIcon(model: model, kind: card.kind, side: SpotTokens.hubStageIcon)
                .frame(width: size.width, height: size.height)
        }
    }

    @ViewBuilder
    private func face(of fit: CardFit) -> some View {
        switch card.kind {
        case .spot(let spot), .store(let spot):
            if let state = card.state {
                CardPreview(spot: spot, face: state.face, size: fit.size, scale: fit.scale, state: state, pictureTimes: card.times, isBare: card.isOffPanel)
                    .background {
                        if card.isOffPanel { SpotTheme.slotDash.dashedRing(of: SpotRoundShape(radius: fit.corner), width: SpotTokens.hubSlotRing, dash: SpotTokens.hubSlotDash) }
                    }
                    .opacity(card.isOff ? SpotTheme.hubOffCard : 1)
            }
        case .page, .row:
            EmptyView()
        }
    }
}
