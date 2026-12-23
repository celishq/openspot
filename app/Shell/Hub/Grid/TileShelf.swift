import OpenspotCore
import SwiftUI

@MainActor
final class TileShelf {
    private var sections: [TileLayout.Section] = []
    private(set) var grid = TileLayout(sections: [], width: 0, words: TileDrawing.words)
    private(set) var tiles: [String: Tile] = [:]
    private var groups: [TileGroup] = []

    func take(_ next: [TileGroup]) {
        guard next != groups else { return }
        groups = next
        tiles = Dictionary(next.flatMap(\.tiles).map { ($0.id, $0) }) { first, _ in first }
        sections = next.map { group in
            .init(id: group.id, tiles: group.tiles.map { .init(id: $0.id, line: $0.caption.map(TileDrawing.lineWidth), hasFoot: $0.hasFoot) })
        }
    }

    func lay(width: CGFloat, heads: [String: CGFloat]) {
        let headed = sections.map { section in
            var section = section
            section.head = heads[section.id] ?? 0
            return section
        }
        grid = TileLayout(sections: headed, width: width, words: TileDrawing.words)
    }

    var stage: CGSize {
        CGSize(width: grid.tileWidth, height: SpotTokens.hubStage(width: grid.tileWidth))
    }

    func nearest(to middle: CGFloat, count: Int) -> [String] {
        let near = tiles.keys.compactMap { id in grid.frame(of: id).map { (id: id, distance: abs($0.midY - middle)) } }
        return near.sorted { $0.distance < $1.distance }.prefix(count).map(\.id)
    }
}
