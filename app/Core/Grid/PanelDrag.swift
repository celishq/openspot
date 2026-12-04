import Foundation

public struct PanelDrag: Sendable {
    public struct Guides: Sendable, Equatable {
        public let area: CGRect
        public let ridesVertical: Bool
        public let ridesHorizontal: Bool

        public init(area: CGRect, ridesVertical: Bool, ridesHorizontal: Bool) {
            self.area = area
            self.ridesVertical = ridesVertical
            self.ridesHorizontal = ridesHorizontal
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
        let last = guides?.area == area ? guides : nil
        let ridesVertical = Self.rides(point.x - area.midX, wasRiding: last?.ridesVertical == true)
        let ridesHorizontal = Self.rides(point.y - area.midY, wasRiding: last?.ridesHorizontal == true)
        if ridesVertical { origin.x = area.midX - anchor.x }
        if ridesHorizontal { origin.y = area.midY - anchor.y }
        guides = Guides(area: area, ridesVertical: ridesVertical, ridesHorizontal: ridesHorizontal)
        return CGPoint(x: origin.x.rounded(.down), y: origin.y.rounded(.down))
    }

    private static func rides(_ distance: CGFloat, wasRiding: Bool) -> Bool {
        abs(distance) <= (wasRiding ? SpotTokens.panelGuideRail : SpotTokens.panelGuideSnap)
    }
}
