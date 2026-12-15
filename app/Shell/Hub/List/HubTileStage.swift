import OpenspotCore
import SwiftUI

struct HubTileStage: View {
    let model: SpotsModel
    let shelf: HubTileShelf
    let face: HubTileFace

    var body: some View {
        let size = shelf.stage
        if let fit = face.size.map({ CardFit(size: $0, onStage: size) }) {
            card(scale: fit.scale)
                .frame(width: fit.rect.width, height: fit.rect.height)
                .modifier(HubLiftedSlot(hub: model.hub, id: face.id, shape: SpotRoundShape(radius: fit.corner)))
                .frame(width: size.width, height: size.height)
        } else {
            HubItemIcon(model: model, kind: face.kind, side: SpotTokens.hubStageIcon)
                .frame(width: size.width, height: size.height)
        }
    }

    @ViewBuilder
    private func card(scale: CGFloat) -> some View {
        switch face.kind {
        case .spot(let spot):
            HubTilePreview(model: model, id: face.id, spot: spot, scale: scale)
        case .store(let spot):
            if let card = face.card { StoreCardPreview(spot: spot, card: card, scale: scale) }
        case .page, .row:
            EmptyView()
        }
    }
}
