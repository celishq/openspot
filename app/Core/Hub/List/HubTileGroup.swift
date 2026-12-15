import Foundation

public struct HubTileGroup: Identifiable, Equatable, Sendable {
    public let head: HubGroup
    public let tiles: [HubTileFace]

    init(_ group: HubGroup, cards: [String: SampleCard]) {
        head = group.head
        tiles = group.isFolded ? [] : group.items.map { item in HubTileFace(item, card: item.isYours ? nil : cards[item.id]) }
    }

    public var id: String {
        head.id
    }
}
