import Foundation

public struct MenuDemo: Equatable, Sendable {
    public let type: Thing.ContentType
    public let menu: ActionMenu
    public internal(set) var isGrown = false

    static let place = SpotPlacement(index: 0, row: 0, column: 0, size: .wide)

    public var card: CGRect {
        let origin = SpotTokens.panelOrigin()
        return Self.place.rect.offsetBy(dx: origin.x, dy: origin.y)
    }
}
