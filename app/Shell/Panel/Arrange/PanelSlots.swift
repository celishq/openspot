import OpenspotCore
import SwiftUI

struct PanelSlots: View, Equatable {
    let cells: [PanelCell]

    var body: some View {
        let shape = SpotRoundShape(SurfaceEdge(card: .small))
        ZStack(alignment: .topLeading) {
            ForEach(cells, id: \.self) { cell in
                let rect = cell.rect
                shape
                    .fill(SpotTheme.ink.opacity(SpotTheme.track))
                    .frame(width: rect.width, height: rect.height)
                    .allowsHitTesting(false)
                    .offset(x: rect.minX, y: rect.minY)
            }
        }
    }
}
