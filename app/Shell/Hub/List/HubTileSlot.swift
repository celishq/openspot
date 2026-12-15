import SwiftUI

enum HubTileSlot: Equatable {
    case board
    case head(String)
    case stage(String)

    struct Key: LayoutValueKey {
        static let defaultValue = HubTileSlot.board
    }
}
