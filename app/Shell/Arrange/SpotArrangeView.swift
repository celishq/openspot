import OpenspotCore
import SwiftUI

struct SpotArrangeView: View {
    static let space = "arrange"

    let model: SpotsModel
    let size: CGSize
    let windowOrigin: CGPoint
    var glimpse: DesktopPicture?
    var desktop: DesktopPicture?
    @State private var drag = StoreDrag()

    var body: some View {
        ZStack(alignment: .topLeading) {
            SpotArrangeCover(glimpse: glimpse, desktop: desktop)
            if let layout = model.shelf.layout {
                let room = Self.room(of: layout[.left], in: layout)
                SpotRoundShape(radius: SpotTokens.arrangeRegionRadius)
                    .fill(SpotTheme.ink.opacity(drag.isOverTarget ? SpotTheme.fill : SpotTheme.track))
                    .frame(width: room.width, height: room.height)
                    .offset(x: room.minX, y: room.minY)
                    .allowsHitTesting(false)
                SpotShelf(model: model, layout: layout, width: size.width)
                    .frame(width: size.width, height: layout.room)
                    .offset(y: layout.band.lowerBound)
                if let store = model.arrangeStore {
                    let shop = Self.room(of: layout[.right], in: layout)
                    SpotArrangeStore(store: store, drag: drag, width: shop.width - 2 * SpotTokens.arrangeRegionPadding)
                        .frame(width: shop.width, height: shop.height)
                        .offset(x: shop.minX, y: shop.minY)
                }
            }
            if let panel = model.shelf.layout?.panel {
                SpotArrangeBar(model: model)
                    .frame(width: panel.width, height: SpotTokens.arrangeBar)
                    .offset(x: panel.minX)
            }
            SpotArrangeFoot(model: model)
                .frame(width: size.width, height: SpotTokens.arrangeFoot)
                .offset(y: size.height - SpotTokens.arrangeFoot)
            if let store = model.arrangeStore {
                StoreCarriedCard(drag: drag, cards: store.cards)
                ArrangeModal(store: store, model: model, size: size)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .coordinateSpace(name: Self.space)
        .onAppear { takeTarget() }
        .onChange(of: model.shelf.layout) { takeTarget() }
    }

    private func takeTarget() {
        guard let layout = model.shelf.layout else { return }
        drag.take(target: Self.room(of: layout[.left], in: layout).union(layout.panel))
    }

    private static func room(of column: ShelfLayout.Column, in layout: ShelfLayout) -> CGRect {
        let pad = SpotTokens.arrangeRegionPadding
        let top = layout.band.lowerBound + SpotTokens.scrollFadeLength - pad
        return CGRect(x: column.x - pad, y: top, width: column.width + 2 * pad, height: layout.band.upperBound - SpotTokens.scrollFadeLength + pad - top)
    }
}

private struct ArrangeModal: View {
    let store: Store
    let model: SpotsModel
    let size: CGSize

    var body: some View {
        ZStack {
            if store.isModal, store.page != nil {
                SpotTheme.arrangeCover
                    .contentShape(Rectangle())
                    .onTapGesture { store.closeModal() }
                StoreView(store: store, model: model, drawsModal: true)
                    .background(SpotTheme.window, in: SpotRoundShape(radius: SpotTokens.arrangeRegionRadius))
                    .clipShape(SpotRoundShape(radius: SpotTokens.arrangeRegionRadius))
                    .transition(.opacity)
            }
            if let ask = store.ask {
                StoreAskView(store: store, ask: ask)
                    .background(SpotTheme.window, in: SpotRoundShape(radius: SpotTokens.arrangeRegionRadius))
                    .clipShape(SpotRoundShape(radius: SpotTokens.arrangeRegionRadius))
            }
        }
        .frame(width: size.width, height: size.height)
    }
}
