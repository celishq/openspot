import AppKit
import OpenspotCore
import SwiftUI

struct TileGrid: NSViewRepresentable {
    let model: SpotsModel
    let shelf: TileShelf
    let groups: [TileGroup]
    let foot: CGFloat
    let chosen: Set<String>
    let lifted: String?
    let palette: SpotPalette
    let goes: Int

    func makeNSView(context: Context) -> TileScroll {
        TileScroll(model: model, shelf: shelf)
    }

    func updateNSView(_ scroll: TileScroll, context: Context) {
        scroll.take(foot: foot)
        scroll.page.take(groups)
        scroll.page.board.take(chosen: chosen, lifted: lifted, palette: palette, goes: goes, start: model.hub.listStart)
    }
}
