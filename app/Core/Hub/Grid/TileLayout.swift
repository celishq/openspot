import CoreGraphics
import Foundation

public struct TileLayout: Equatable, Sendable {
    public struct Words: Equatable, Sendable {
        public let title: CGFloat
        public let line: CGFloat

        public init(title: CGFloat, line: CGFloat) {
            self.title = title
            self.line = line
        }
    }

    public struct Entry: Equatable, Sendable {
        let id: String
        let line: CGFloat?
        let hasFoot: Bool

        public init(id: String, line: CGFloat?, hasFoot: Bool = false) {
            self.id = id
            self.line = line
            self.hasFoot = hasFoot
        }
    }

    public struct Section: Equatable, Sendable {
        public let id: String
        public var head: CGFloat
        let tiles: [Entry]

        public init(id: String, head: CGFloat = 0, tiles: [Entry]) {
            self.id = id
            self.head = head
            self.tiles = tiles
        }
    }

    private struct Row: Equatable {
        let top: CGFloat
        let height: CGFloat
        let ids: [String]
    }

    public let height: CGFloat
    public let tileWidth: CGFloat
    private let rows: [Row]
    private let frames: [String: CGRect]
    private let heads: [String: CGRect]

    public init(sections: [Section], width: CGFloat, words: Words) {
        let gap = SpotTokens.hubTileGap
        let columns = max(1, Int((width + gap) / (SpotTokens.hubTileLeast + gap)))
        let tileWidth = max(0, min(SpotTokens.hubTile, (width - gap * CGFloat(columns - 1)) / CGFloat(columns))).rounded(.down)
        var frames: [String: CGRect] = [:]
        var heads: [String: CGRect] = [:]
        var rows: [Row] = []
        var top: CGFloat = 0
        for section in sections {
            if section.head > 0 {
                let head = section.head.rounded(.up)
                heads[section.id] = CGRect(x: 0, y: top, width: width, height: head)
                top += head + gap
            }
            for start in stride(from: 0, to: section.tiles.count, by: columns) {
                let row = section.tiles[start..<min(start + columns, section.tiles.count)]
                let lines: CGFloat = row.compactMap(\.line).map { $0 > tileWidth ? 2 : 1 }.max() ?? 0
                let caption = lines > 0 ? SpotTokens.hubRowGap + lines * words.line : 0
                let foot = row.contains(where: \.hasFoot) ? SpotTokens.hubTileInset + SpotTokens.hubTileFoot(line: words.line) : 0
                let height = (SpotTokens.hubStage(width: tileWidth) + SpotTokens.hubTileInset + words.title + caption + foot).rounded(.up)
                for (column, tile) in row.enumerated() {
                    frames[tile.id] = CGRect(x: CGFloat(column) * (tileWidth + gap), y: top, width: tileWidth, height: height)
                }
                rows.append(Row(top: top, height: height, ids: row.map(\.id)))
                top += height + gap
            }
        }
        self.frames = frames
        self.heads = heads
        self.rows = rows
        self.tileWidth = tileWidth
        height = max(0, top - gap)
    }

    public func frame(of id: String) -> CGRect? {
        frames[id]
    }

    public func head(of id: String) -> CGRect? {
        heads[id]
    }

    public func tiles(in band: ClosedRange<CGFloat>) -> [String] {
        var low = 0
        var high = rows.count
        while low < high {
            let middle = (low + high) / 2
            if rows[middle].top + rows[middle].height < band.lowerBound { low = middle + 1 } else { high = middle }
        }
        return rows[low...].prefix { $0.top <= band.upperBound }.flatMap(\.ids)
    }

    public func tile(at point: CGPoint) -> String? {
        tiles(in: point.y...point.y).first { frames[$0]?.contains(point) == true }
    }
}
