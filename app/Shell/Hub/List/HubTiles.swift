import AppKit
import OpenspotCore
import SwiftUI

struct HubTiles: NSViewRepresentable {
    let model: SpotsModel
    let shelf: HubTileShelf
    let groups: [HubTileGroup]
    let chosen: Set<String>
    let ink: SpotColor
    let fill: Double
    let goes: Int

    func makeNSView(context: Context) -> HubTileBoard {
        HubTileBoard(model: model, shelf: shelf)
    }

    func updateNSView(_ board: HubTileBoard, context: Context) {
        board.take(chosen: chosen, ink: ink, fill: fill, goes: goes, start: model.hub.listStart)
    }
}
