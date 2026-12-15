import Foundation

public struct HubTileGroup: Identifiable, Equatable, Sendable {
    public let head: HubGroup
    public let tiles: [HubTileFace]

    init(_ group: HubGroup) {
        head = group.head
        tiles = group.isFolded ? [] : group.items.map(HubTileFace.init)
    }

    public var id: String {
        head.id
    }
}
