import OpenspotCore
import SwiftUI

@MainActor
final class HubTileShelf {
    private var sections: [HubGridLayout.Section] = []
    private(set) var grid = HubGridLayout(sections: [], width: 0, words: HubTilePrint.words)
    private(set) var faces: [String: HubTileFace] = [:]
    private var groups: [HubTileGroup] = []

    func take(_ next: [HubTileGroup]) {
        guard next != groups else { return }
        groups = next
        faces = Dictionary(next.flatMap(\.tiles).map { ($0.id, $0) }) { first, _ in first }
        sections = next.map { group in
            .init(id: group.id, tiles: group.tiles.map { .init(id: $0.id, line: HubTilePrint.lineWidth(of: $0.line)) })
        }
    }

    func lay(width: CGFloat, heads: [String: CGFloat]) {
        let headed = sections.map { section in
            var section = section
            section.head = heads[section.id] ?? 0
            return section
        }
        grid = HubGridLayout(sections: headed, width: width, words: HubTilePrint.words)
    }

    var stage: CGSize {
        CGSize(width: grid.tileWidth, height: SpotTokens.hubStage(width: grid.tileWidth))
    }

    func nearest(to middle: CGFloat, count: Int) -> [String] {
        let near = faces.keys.compactMap { id in grid.frame(of: id).map { (id: id, distance: abs($0.midY - middle)) } }
        return near.sorted { $0.distance < $1.distance }.prefix(count).map(\.id)
    }
}
