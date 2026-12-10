import OpenspotCore
import SwiftUI

struct SpotSubmenuPicture: View {
    let model: SpotsModel

    var body: some View {
        layer
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .ignoresSafeArea()
    }

    @ViewBuilder
    private var layer: some View {
        if let row = model.menuSession?.submenuRow, let frame = model.menuFrame, let rows = model.menu?.submenu?.rows.count, let bounds = model.library.bounds {
            let rect = frame.submenuRect(beside: row, rows: rows, in: bounds)
            let origin = model.library.panelOrigin
            SpotSubmenuView(model: model)
                .frame(width: rect.width, height: rect.height)
                .offset(x: origin.x + rect.minX, y: origin.y + rect.minY)
        }
    }
}
