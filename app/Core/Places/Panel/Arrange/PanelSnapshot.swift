import Foundation

struct PanelSnapshot: Equatable, Sendable {
    struct Card: Equatable, Sendable {
        let isNamed: Bool
        let isOnPanel: Bool?
        let size: SpotSize?
        let cells: [Int: PanelCell]?
    }

    let cards: [String: Card]
    let columns: Int
}
