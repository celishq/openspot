import OpenspotCore
import SwiftUI

struct SpotArrangeView: View {
    static let space = "arrange"

    let model: SpotsModel
    let size: CGSize
    let windowOrigin: CGPoint
    var glimpse: DesktopPicture?
    var desktop: DesktopPicture?
    var soft: DesktopPicture?
    @State private var drag = StoreDrag()

    var body: some View {
        ZStack(alignment: .topLeading) {
            SpotArrangeCover(glimpse: glimpse, desktop: desktop)
            if let layout = model.shelf.layout {
                let room = Self.room(of: .left, in: layout, size: size)
                let shop = Self.room(of: .right, in: layout, size: size)
                if let soft {
                    SpotArrangeFrost(picture: soft, room: room, slots: slots)
                }
                SpotRoundShape(radius: SpotTokens.arrangeRegionRadius)
                    .fill(SpotTheme.ink.opacity(drag.isOverTarget ? SpotTheme.fill : SpotTheme.track))
                    .frame(width: room.width, height: room.height)
                    .offset(x: room.minX, y: room.minY)
                    .allowsHitTesting(false)
                if model.arrangeStore != nil {
                    SpotRoundShape(radius: SpotTokens.arrangeRegionRadius)
                        .fill(SpotTheme.window)
                        .frame(width: shop.width, height: shop.height)
                        .offset(x: shop.minX, y: shop.minY)
                        .allowsHitTesting(false)
                }
                SpotShelf(model: model, layout: layout, width: size.width)
                    .frame(width: size.width, height: layout.room)
                    .offset(y: layout.band.lowerBound)
                if let store = model.arrangeStore {
                    let column = layout[.right]
                    let pad = SpotTokens.arrangeRegionPadding
                    SpotArrangeStore(model: model, store: store, drag: drag, width: column.width + 2 * pad)
                        .frame(height: size.height - shop.minY)
                        .offset(x: column.x - pad, y: shop.minY)
                }
            }
            if let panel = model.shelf.layout?.panel {
                SpotArrangeBar(model: model)
                    .frame(width: panel.width, height: SpotTokens.arrangeBar)
                    .offset(x: panel.minX)
            }
            if let store = model.arrangeStore {
                StoreCarriedCard(drag: drag, cards: store.cards)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .coordinateSpace(name: Self.space)
        .onAppear { takeTarget() }
        .onChange(of: model.shelf.layout) { takeTarget() }
    }

    private var slots: [CGRect] {
        let origin = SpotTokens.panelOrigin(scrollOffset: model.panelScroll)
        return model.freeCells.map { cell in
            SpotPlacement(index: 0, row: cell.row, column: cell.column, size: .small).rect
                .offsetBy(dx: windowOrigin.x + origin.x, dy: windowOrigin.y + origin.y)
        }
    }

    private func takeTarget() {
        guard let layout = model.shelf.layout else { return }
        drag.take(target: Self.room(of: .left, in: layout, size: size).union(layout.panel))
    }

    private static func room(of side: ShelfSide, in layout: ShelfLayout, size: CGSize) -> CGRect {
        let pad = SpotTokens.arrangeRegionPadding
        let bleed = SpotTokens.arrangeRegionRadius
        let column = layout[side]
        let top = layout.band.lowerBound + SpotTokens.scrollFadeLength - pad
        let x = side == .left ? -bleed : column.x - pad
        let end = side == .left ? column.x + column.width + pad : size.width + bleed
        return CGRect(x: x, y: top, width: end - x, height: size.height + bleed - top)
    }
}
