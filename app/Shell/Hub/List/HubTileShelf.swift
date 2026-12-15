import OpenspotCore
import SwiftUI

@MainActor
final class HubTileShelf {
    private static let byteLimit = 24 << 20

    private(set) var sections: [HubGridLayout.Section] = []
    let laid = HubLaidGrid(HubGridLayout(sections: [], width: 0, words: HubTilePrint.words))
    private(set) var faces: [String: HubTileFace] = [:]
    private var images = HubTilePrints<HubTileImage>(limit: byteLimit, bytes: \.bytes)
    private var groups: [HubTileGroup] = []

    func take(_ next: [HubTileGroup]) {
        guard next != groups else { return }
        groups = next
        faces = Dictionary(next.flatMap(\.tiles).map { ($0.id, $0) }) { first, _ in first }
        sections = next.map { group in
            .init(id: group.id, tiles: group.tiles.map { .init(id: $0.id, line: HubTilePrint.lineWidth(of: $0.line)) })
        }
    }

    var grid: HubGridLayout {
        laid.grid
    }

    var stage: CGSize {
        CGSize(width: grid.tileWidth, height: SpotTokens.hubStage(width: grid.tileWidth))
    }

    var isEmpty: Bool {
        images.isEmpty
    }

    func image(of id: String) -> HubTileImage? {
        images[id]
    }

    func keep(_ image: HubTileImage, of id: String, near: [String]) {
        images.keep(image, of: id, sparing: near)
    }

    func empty() {
        images.empty()
    }

    func nearest(_ ids: [String], to middle: CGFloat, scale: CGFloat) -> [String] {
        let bytes = Int(stage.width * scale * stage.height * scale) * 4
        let sorted = ids.sorted { distance($0, from: middle) < distance($1, from: middle) }
        guard bytes > 0 else { return [] }
        return Array(sorted.prefix(Self.byteLimit / bytes))
    }

    private func distance(_ id: String, from middle: CGFloat) -> CGFloat {
        abs((grid.frame(of: id)?.midY ?? .infinity) - middle)
    }
}
