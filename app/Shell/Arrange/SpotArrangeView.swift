import OpenspotCore
import SwiftUI

struct SpotArrangeView: View {
    let model: SpotsModel
    let size: CGSize
    let windowOrigin: CGPoint
    var glimpse: DesktopPicture?
    var desktop: DesktopPicture?
    var soft: DesktopPicture?

    var body: some View {
        ZStack(alignment: .topLeading) {
            SpotArrangeCover(glimpse: glimpse, desktop: desktop)
            if let soft {
                SpotArrangeFrost(picture: soft, slots: slots)
            }
            if let panel = model.shelf.layout?.panel {
                SpotArrangeBar(model: model)
                    .frame(width: panel.width, height: SpotTokens.arrangeBar)
                    .offset(x: panel.minX)
            }
            ManageView(model: model, origin: windowOrigin)
                .frame(width: max(size.width - SpotTokens.manageLeft - SpotTokens.manageMargin, 0), height: max(size.height - 2 * SpotTokens.manageMargin, 0))
                .offset(x: SpotTokens.manageLeft, y: SpotTokens.manageMargin)
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }

    private var slots: [CGRect] {
        let origin = SpotTokens.panelOrigin(scrollOffset: model.panelScroll)
        return model.freeCells.map { cell in
            SpotPlacement(index: 0, row: cell.row, column: cell.column, size: .small).rect
                .offsetBy(dx: windowOrigin.x + origin.x, dy: windowOrigin.y + origin.y)
        }
    }
}
