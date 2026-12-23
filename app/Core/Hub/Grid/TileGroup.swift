import Foundation

public struct TileGroup: Identifiable, Equatable, Sendable {
    public let head: HubGroup
    public let tiles: [Tile]

    init(_ group: HubGroup, cards: [String: SampleCard]) {
        head = group.head
        tiles = group.isFolded ? [] : group.items.compactMap { item in Tile(item, card: item.isYours ? nil : cards[item.id]) }
    }

    public var id: String {
        head.id
    }
}
