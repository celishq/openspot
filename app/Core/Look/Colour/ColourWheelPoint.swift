import Foundation

public struct ColourWheelPoint: Equatable, Sendable {
    public var hue: Double
    public var saturation: Double
    public var brightness: Double

    public init(hue: Double, saturation: Double, brightness: Double) {
        self.hue = hue
        self.saturation = saturation
        self.brightness = brightness
    }

    public init(of colour: HexColor) {
        let top = max(colour.red, colour.green, colour.blue), bottom = min(colour.red, colour.green, colour.blue)
        let range = top - bottom
        brightness = top
        saturation = top > 0 ? range / top : 0
        guard range > 0 else {
            hue = 0
            return
        }
        let turn: Double = switch top {
        case colour.red: (colour.green - colour.blue) / range
        case colour.green: 2 + (colour.blue - colour.red) / range
        default: 4 + (colour.red - colour.green) / range
        }
        hue = (turn / 6).truncatingRemainder(dividingBy: 1) + (turn < 0 ? 1 : 0)
    }

    public init(atX x: Double, y: Double, brightness: Double) {
        let distance = (x * x + y * y).squareRoot()
        let angle = atan2(-y, x) / (2 * .pi)
        hue = angle < 0 ? angle + 1 : angle
        saturation = min(distance, 1)
        self.brightness = brightness
    }

    public var place: (x: Double, y: Double) {
        let angle = hue * 2 * .pi
        return (cos(angle) * saturation, -sin(angle) * saturation)
    }

    public var colour: HexColor {
        let part = { (shift: Double) -> Double in
            let k = (shift + self.hue * 6).truncatingRemainder(dividingBy: 6)
            return self.brightness - self.brightness * self.saturation * max(0, min(k, 4 - k, 1))
        }
        return HexColor(red: part(5), green: part(3), blue: part(1))
    }
}
