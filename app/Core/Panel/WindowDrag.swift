import Foundation

public struct WindowDrag: Sendable {
    public struct Guides: Sendable, Equatable {
        public let area: CGRect
        public let isRidden: Bool

        public init(area: CGRect, isRidden: Bool) {
            self.area = area
            self.isRidden = isRidden
        }
    }

    private let screens: [ScreenPlace.Screen]
    private let anchor: CGPoint
    private let grip: CGPoint
    public private(set) var guides: Guides?

    public init(screens: [ScreenPlace.Screen], frame: CGRect, anchor: CGPoint, pointer: CGPoint) {
        self.screens = screens
        self.anchor = anchor
        grip = CGPoint(x: pointer.x - frame.minX, y: pointer.y - frame.minY)
    }

    public mutating func move(to pointer: CGPoint) -> CGPoint {
        var origin = CGPoint(x: pointer.x - grip.x, y: pointer.y - grip.y)
        let point = CGPoint(x: origin.x + anchor.x, y: origin.y + anchor.y)
        guard let area = screens.first(where: { $0.frame.contains(point) })?.area else {
            guides = nil
            return CGPoint(x: origin.x.rounded(.down), y: origin.y.rounded(.down))
        }
        let wasRiding = guides?.area == area && guides?.isRidden == true
        let isRidden = abs(point.x - area.midX) <= (wasRiding ? SpotTokens.windowGuideRail : SpotTokens.windowGuideSnap)
        if isRidden { origin.x = area.midX - anchor.x }
        guides = Guides(area: area, isRidden: isRidden)
        return CGPoint(x: origin.x.rounded(.down), y: origin.y.rounded(.down))
    }
}
