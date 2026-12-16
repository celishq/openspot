import AppKit
import OpenspotCore
import SwiftUI

struct TileGrid: NSViewControllerRepresentable {
    let model: SpotsModel
    let shelf: TileShelf
    let groups: [TileGroup]
    let bars: EdgeInsets
    let chosen: Set<String>
    let lifted: String?
    let palette: SpotPalette
    let goes: Int

    func makeNSViewController(context: Context) -> TileColumn {
        TileColumn(model: model, shelf: shelf)
    }

    func updateNSViewController(_ column: TileColumn, context: Context) {
        column.take(head: bars.top, foot: bars.bottom)
        column.scroll.page.take(groups)
        column.scroll.page.board.take(chosen: chosen, lifted: lifted, palette: palette, goes: goes, start: model.hub.listStart)
    }
}
