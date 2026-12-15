import OpenspotCore
import SwiftUI

@MainActor
final class HubTileShelf {
    private static let cardBytes = 16 << 20
    private static let faceBytes = 24 << 20

    private var sections: [HubGridLayout.Section] = []
    private(set) var grid = HubGridLayout(sections: [], width: 0, words: HubTilePrint.words)
    private(set) var faces: [String: HubTileFace] = [:]
    private var images = HubTilePrints<HubTileImage>(limit: cardBytes, bytes: \.bytes)
    private var prints = HubTilePrints<HubFaceImage>(limit: faceBytes, bytes: \.bytes)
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

    var hasNoCard: Bool {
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
        prints.empty()
    }

    func print(of id: String) -> HubFaceImage? {
        prints[id]
    }

    func keep(_ print: HubFaceImage, near: [String]) {
        prints.keep(print, of: print.face.id, sparing: near)
    }

    func nearest(to middle: CGFloat, scale: CGFloat) -> [String] {
        let width = grid.tileWidth * scale
        let card = Int(width * stage.height * scale) * 4
        guard let first = faces.keys.first, let height = grid.frame(of: first)?.height, card > 0 else { return [] }
        let count = min(Self.cardBytes / card, Self.faceBytes / (Int(width * height * scale) * 4))
        let grid = grid
        let near = faces.keys.compactMap { id in grid.frame(of: id).map { (id: id, distance: abs($0.midY - middle)) } }
        return near.sorted { $0.distance < $1.distance }.prefix(count).map(\.id)
    }
}
