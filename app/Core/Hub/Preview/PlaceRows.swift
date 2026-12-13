import Foundation

public struct PlaceRows: Equatable, Sendable {
    private var bands: [SpotPlace: ClosedRange<CGFloat>] = [:]

    public init() {}

    public mutating func keep(_ place: SpotPlace, at band: ClosedRange<CGFloat>) {
        if bands[place] != band { bands[place] = band }
    }

    public func place(at y: CGFloat) -> SpotPlace? {
        bands.min { Self.order(y, $0.value, $1.value) }?.key
    }

    private static func order(_ y: CGFloat, _ one: ClosedRange<CGFloat>, _ other: ClosedRange<CGFloat>) -> Bool {
        let near = (distance(of: y, to: one), one.lowerBound)
        let far = (distance(of: y, to: other), other.lowerBound)
        return near < far
    }

    private static func distance(of y: CGFloat, to band: ClosedRange<CGFloat>) -> CGFloat {
        band.contains(y) ? 0 : min(abs(y - band.lowerBound), abs(y - band.upperBound))
    }
}
