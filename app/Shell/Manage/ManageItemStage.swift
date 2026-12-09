import OpenspotCore
import SwiftUI

struct ManageItemStage: View {
    let model: SpotsModel
    let item: ManageItem

    var body: some View {
        GeometryReader { box in
            if let fit = model.stageFit(of: item, in: box.size) {
                preview(scale: fit.scale)
                    .frame(width: fit.rect.width, height: fit.rect.height)
                    .modifier(ManageLiftedSlot(manage: model.manage, id: item.id, shape: SpotRoundShape(radius: fit.corner)))
                    .contentShape(Rectangle())
                    .modifier(ManageItemDrag(model: model, id: item.id, holdsWhereGrabbed: true))
                    .offset(x: fit.rect.minX, y: fit.rect.minY)
            } else {
                ManageItemIcon(model: model, item: item, side: SpotTokens.manageStageIcon)
                    .frame(width: box.size.width, height: box.size.height)
            }
        }
        .background(stage)
    }

    @ViewBuilder
    private var stage: some View {
        if let spot = item.spot {
            let tint = spot.fileIcon == nil ? SpotTheme.settingsSpot(spot.id, symbol: spot.symbol) : SpotTheme.ink.color
            LinearGradient(colors: [tint.opacity(SpotTheme.manageStageTop), tint.opacity(SpotTheme.manageStageBottom)], startPoint: .top, endPoint: .bottom)
        }
    }

    @ViewBuilder
    private func preview(scale: CGFloat) -> some View {
        switch item.kind {
        case .spot(let spot):
            ManageTilePreview(model: model, id: item.id, spot: spot, scale: scale)
        case .store(let spot):
            if let samples = model.samples(of: item.id), samples.drawsCard {
                StoreCardPreview(spot: spot, face: samples.face, size: samples.size, scale: scale)
            } else {
                ManageTileIcon(spot: spot)
            }
        case .page, .account, .row:
            EmptyView()
        }
    }
}
