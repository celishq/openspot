import OpenspotCore
import SwiftUI

struct ManageItemStage: View {
    let model: SpotsModel
    let item: ManageItem
    let origin: CGPoint
    var limit: CGFloat = 1

    var body: some View {
        GeometryReader { box in
            preview(in: box.size)
                .frame(width: box.size.width, height: box.size.height)
        }
        .background(stage)
        .contentShape(Rectangle())
        .modifier(ManageItemDrag(model: model, id: item.id, origin: origin))
    }

    @ViewBuilder
    private var stage: some View {
        if let spot = item.spot {
            let tint = spot.fileIcon == nil ? SpotTheme.settingsSpot(spot.id, symbol: spot.symbol) : SpotTheme.ink.color
            LinearGradient(colors: [tint.opacity(SpotTheme.manageStageTop), tint.opacity(SpotTheme.manageStageBottom)], startPoint: .top, endPoint: .bottom)
        }
    }

    @ViewBuilder
    private func preview(in box: CGSize) -> some View {
        switch item.kind {
        case .spot(let spot):
            ManageTilePreview(model: model, id: item.id, spot: spot, box: box, limit: limit)
        case .store(let spot):
            if let samples = item.samples, samples.drawsCard {
                StoreCardPreview(spot: spot, face: samples.face, size: samples.size, scale: ManageTile.scale(of: samples.size, in: box, limit: limit))
            } else {
                ManageTileIcon(spot: spot)
            }
        case .page, .account, .row:
            ManageItemIcon(model: model, item: item, side: SpotTokens.manageStageIcon)
        }
    }
}
