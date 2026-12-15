import AppKit
import OpenspotCore
import SwiftUI

struct HubTiles: NSViewRepresentable {
    let model: SpotsModel
    let shelf: HubTileShelf
    let groups: [HubTileGroup]
    let foot: CGFloat
    let chosen: Set<String>
    let lifted: String?
    let palette: SpotPalette
    let goes: Int

    func makeNSView(context: Context) -> HubTileScroll {
        HubTileScroll(model: model, shelf: shelf)
    }

    func updateNSView(_ scroll: HubTileScroll, context: Context) {
        scroll.take(foot: foot)
        scroll.page.take(groups)
        scroll.page.board.take(chosen: chosen, lifted: lifted, palette: palette, goes: goes, start: model.hub.listStart)
    }
}
