import OpenspotCore
import SwiftUI

struct LibrarySlotLight: View {
    let light: LibraryLight

    var body: some View {
        let shape = SpotRoundShape(SurfaceEdge(card: .small))
        ZStack(alignment: .topLeading) {
            ForEach(light.cells, id: \.self) { cell in
                let rect = SpotPlacement(index: 0, row: cell.row, column: cell.column, size: .small).rect
                SpotTheme.accent.ring(of: shape, width: SpotTokens.ring)
                    .frame(width: rect.width, height: rect.height)
                    .offset(x: rect.minX, y: rect.minY)
            }
        }
        .allowsHitTesting(false)
    }
}
