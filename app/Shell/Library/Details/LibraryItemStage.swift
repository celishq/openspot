import OpenspotCore
import SwiftUI

struct LibraryItemStage: View {
    let model: SpotsModel
    let item: LibraryListItem

    var body: some View {
        GeometryReader { box in
            if let fit = model.stageFit(of: item, in: box.size) {
                preview(scale: fit.scale)
                    .frame(width: fit.rect.width, height: fit.rect.height)
                    .modifier(LibraryLiftedSlot(library: model.library, id: item.id, shape: SpotRoundShape(radius: fit.corner)))
                    .contentShape(Rectangle())
                    .modifier(LibraryItemDrag(model: model, id: item.id, holdsWhereGrabbed: true))
                    .offset(x: fit.rect.minX, y: fit.rect.minY)
            } else {
                LibraryItemIcon(model: model, item: item, side: SpotTokens.libraryStageIcon)
                    .frame(width: box.size.width, height: box.size.height)
            }
        }
        .background(stage)
    }

    @ViewBuilder
    private var stage: some View {
        if let spot = item.spot {
            let tint = spot.fileIcon == nil ? SpotTheme.settingsSpot(spot.id, symbol: spot.symbol) : SpotTheme.ink.color
            LinearGradient(colors: [tint.opacity(SpotTheme.libraryStageTop), tint.opacity(SpotTheme.libraryStageBottom)], startPoint: .top, endPoint: .bottom)
        }
    }

    @ViewBuilder
    private func preview(scale: CGFloat) -> some View {
        switch item.kind {
        case .spot(let spot):
            LibraryTilePreview(model: model, id: item.id, spot: spot, scale: scale)
        case .store(let spot):
            StoreCardPreview(spot: spot, face: model.samples(of: item.id)?.face ?? .empty, size: model.storeCardSize(of: spot, id: item.id), scale: scale, state: model.storeCardState(of: spot, id: item.id))
        case .page, .account, .row:
            EmptyView()
        }
    }
}
