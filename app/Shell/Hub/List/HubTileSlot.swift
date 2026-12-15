import SwiftUI

enum HubTileSlot: Equatable {
    case board
    case head(String)

    struct Key: LayoutValueKey {
        static let defaultValue = HubTileSlot.board
    }
}
