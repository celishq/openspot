import Foundation

public struct ColourHarmony: Equatable, Sendable {
    public private(set) var points: [LookColourRole: ColourWheelPoint]

    public init(points: [LookColourRole: ColourWheelPoint]) {
        self.points = points
    }

    public init(hexes: [LookColourRole: String]) {
        points = hexes.compactMapValues { HexColor(text: $0).map(ColourWheelPoint.init(of:)) }
    }

    public var hexes: [LookColourRole: String] {
        points.mapValues(\.colour.text)
    }

    public mutating func move(_ role: LookColourRole, to place: ColourWheelPoint, keepsHarmony: Bool) {
        let old = points[role] ?? place
        if keepsHarmony {
            let turn = place.hue - old.hue
            for (other, point) in points where other != role {
                var turned = point
                turned.hue = Self.wrap(point.hue + turn)
                points[other] = turned
            }
        }
        points[role] = ColourWheelPoint(hue: place.hue, saturation: place.saturation, brightness: old.brightness)
    }

    public mutating func shade(_ role: LookColourRole, to brightness: Double) {
        points[role]?.brightness = brightness
    }

    public static func shuffled(isDark: Bool, roll: () -> Double) -> ColourHarmony {
        let hue = roll(), vividness = roll(), kind = roll()
        let partners = [0.5, 0.08, 0.33]
        let partner = wrap(hue + partners[min(Int(kind * Double(partners.count)), partners.count - 1)])
        return ColourHarmony(points: [
            .selection: ColourWheelPoint(hue: hue, saturation: 0.7 + vividness * 0.25, brightness: 0.95),
            .background: ColourWheelPoint(hue: partner, saturation: isDark ? 0.55 : 0.06, brightness: isDark ? 0.18 : 0.98),
            .text: ColourWheelPoint(hue: partner, saturation: isDark ? 0.05 : 0.6, brightness: isDark ? 0.97 : 0.18)
        ])
    }

    private static func wrap(_ hue: Double) -> Double {
        let turned = hue.truncatingRemainder(dividingBy: 1)
        return turned < 0 ? turned + 1 : turned
    }
}
