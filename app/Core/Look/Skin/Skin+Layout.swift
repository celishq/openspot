import CoreGraphics
import Foundation

extension Skin {
    public struct Place: Equatable, Sendable {
        public let origin: CGPoint
        public let tile: CGSize
        public let wraps: Bool

        public init(origin: CGPoint, tile: CGSize, wraps: Bool) {
            self.origin = origin
            self.tile = tile
            self.wraps = wraps
        }
    }

    public static let square = CGSize(width: 139, height: 140)
    public static let widest = CGSize(width: 289, height: 140)

    public func place(of frame: CGRect, in panel: CGSize, seed: CGPoint, facts: SkinAtlas.Facts) -> Place {
        switch lay {
        case .pieces:
            let tile = pieceTile(facts)
            let x = self[.x] * tile.width - Self.widest.width / 2 + seed.x
            let y = self[.y] * tile.height - Self.widest.height / 2 + seed.y
            return Place(origin: CGPoint(x: x, y: y), tile: tile, wraps: true)
        case .cards:
            let (origin, tile) = cover(frame.size, facts)
            return Place(origin: origin, tile: tile, wraps: false)
        case .panel:
            let (origin, tile) = cover(panel, facts)
            return Place(origin: CGPoint(x: origin.x + frame.minX, y: origin.y + frame.minY), tile: tile, wraps: false)
        }
    }

    public func shown(in panel: CGSize, card: CGSize = square, facts: SkinAtlas.Facts) -> CGRect {
        let room = lay == .panel ? panel : lay == .cards ? card : Self.widest
        let place = place(of: CGRect(origin: .zero, size: room), in: panel, seed: .zero, facts: facts)
        let width = min(room.width / place.tile.width, 1)
        let height = min(room.height / place.tile.height, 1)
        return CGRect(
            x: min(max(place.origin.x / place.tile.width, 0), 1 - width),
            y: min(max(place.origin.y / place.tile.height, 0), 1 - height),
            width: width, height: height
        )
    }

    private func pieceTile(_ facts: SkinAtlas.Facts) -> CGSize {
        let side = facts.tile * self[.zoom]
        return CGSize(width: facts.aspect >= 1 ? side * facts.aspect : side, height: facts.aspect >= 1 ? side : side / facts.aspect)
    }

    private func cover(_ room: CGSize, _ facts: SkinAtlas.Facts) -> (CGPoint, CGSize) {
        let width = max(room.width, room.height * facts.aspect) * max(self[.zoom], 1)
        let tile = CGSize(width: width, height: width / facts.aspect)
        let x = min(max(self[.x] * tile.width - room.width / 2, 0), tile.width - room.width)
        let y = min(max(self[.y] * tile.height - room.height / 2, 0), tile.height - room.height)
        return (CGPoint(x: x, y: y), tile)
    }
}
