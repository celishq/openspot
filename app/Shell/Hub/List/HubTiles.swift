import AppKit
import OpenspotCore
import SwiftUI

struct HubTiles: NSViewRepresentable {
    let model: SpotsModel
    let shelf: HubTileShelf
    let groups: [HubTileGroup]
    let chosen: Set<String>
    let lifted: String?
    let palette: SpotPalette
    let goes: Int

    func makeNSView(context: Context) -> HubTileBoard {
        HubTileBoard(model: model, shelf: shelf)
    }

    func updateNSView(_ board: HubTileBoard, context: Context) {
        board.take(chosen: chosen, lifted: lifted, palette: palette, goes: goes, start: model.hub.listStart)
    }
}
