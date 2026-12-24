import Foundation

public struct PanelHeight: Equatable, Sendable {
    public enum Place: Equatable, Sendable {
        case panel(roomBelow: CGFloat)
        case search(roomBelow: CGFloat)
        case hub
    }

    public let content: CGFloat
    public let window: CGFloat
    public let scrollFoot: CGFloat
    public let scrolls: Bool

    public init(cards: CGFloat = 0, fieldRoom: CGFloat = 0, in place: Place = .panel(roomBelow: 0)) {
        let whole = Self.whole(cards: cards, fieldRoom: fieldRoom)
        let least = SpotTokens.sevenRowHeight
        switch place {
        case .panel(let room):
            window = least + room
            content = min(whole, window)
            scrollFoot = 0
            scrolls = whole > window
        case .search(let room):
            window = least + room
            content = min(whole, least)
            scrollFoot = room
            scrolls = true
        case .hub:
            window = max(whole, least)
            content = whole
            scrollFoot = 0
            scrolls = false
        }
    }

    public static func whole(cards: CGFloat, fieldRoom: CGFloat = 0) -> CGFloat {
        SpotTokens.layout.windowHeight(cards: cards) + fieldRoom
    }
}
