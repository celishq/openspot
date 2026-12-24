import Foundation

public struct PanelHeight: Equatable, Sendable {
    public let content: CGFloat
    public let window: CGFloat
    public let scrollFoot: CGFloat
    public let scrolls: Bool

    public init(cards: CGFloat = 0, fieldRoom: CGFloat = 0, roomBelow: CGFloat = 0, isFixed: Bool = true) {
        let under = cards > 0 ? SpotTokens.rowGap + cards : 0
        let whole = 2 * SpotTokens.halo + SpotTokens.cell + fieldRoom + under + SpotTokens.hintBlock
        window = SpotTokens.sevenRowHeight + roomBelow
        scrollFoot = isFixed ? 0 : roomBelow
        content = min(whole, window - scrollFoot)
        scrolls = !isFixed || whole > window
    }
}
