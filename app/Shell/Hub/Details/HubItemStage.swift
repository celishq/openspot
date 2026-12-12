import OpenspotCore
import SwiftUI

struct HubItemStage: View {
    let model: SpotsModel
    let item: HubListItem

    var body: some View {
        GeometryReader { box in
            if let fit = model.stageFit(of: item, in: box.size) {
                preview(scale: fit.scale)
                    .frame(width: fit.rect.width, height: fit.rect.height)
                    .modifier(HubLiftedSlot(hub: model.hub, id: item.id, shape: SpotRoundShape(radius: fit.corner)))
                    .contentShape(Rectangle())
                    .modifier(HubItemDrag(model: model, id: item.id, holdsWhereGrabbed: true))
                    .offset(x: fit.rect.minX, y: fit.rect.minY)
            } else {
                HubItemIcon(model: model, item: item, side: SpotTokens.hubStageIcon)
                    .frame(width: box.size.width, height: box.size.height)
            }
        }
        .background(stage)
    }

    @ViewBuilder
    private var stage: some View {
        if let spot = item.spot {
            let tint = spot.fileIcon == nil ? SpotTheme.settingsSpot(spot.id, symbol: spot.symbol) : SpotTheme.ink.color
            LinearGradient(colors: [tint.opacity(SpotTheme.hubStageTop), tint.opacity(SpotTheme.hubStageBottom)], startPoint: .top, endPoint: .bottom)
        }
    }

    @ViewBuilder
    private func preview(scale: CGFloat) -> some View {
        switch item.kind {
        case .spot(let spot):
            HubTilePreview(model: model, id: item.id, spot: spot, scale: scale)
        case .store(let spot):
            StoreCardPreview(spot: spot, card: model.storeCard(of: spot, id: item.id), scale: scale)
        case .page, .account, .row:
            EmptyView()
        }
    }
}
