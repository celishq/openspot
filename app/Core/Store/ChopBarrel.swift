import CoreGraphics
import Foundation

public struct ChopBarrel: Equatable, Sendable {
    public struct Place: Equatable, Sendable {
        public let center: CGPoint
        public let side: CGFloat
        public let opacity: Double
        public let focus: Double
    }

    public let count: Int
    public let height = SpotTokens.chopTile + SpotTokens.chopGap * 2

    public init(count: Int) {
        self.count = count
    }

    public var owner: Double {
        Double(max(count - 1, 0))
    }

    public var reach: CGFloat {
        Self.offset(at: SpotTokens.chopBarrelFadeEnd) + Self.side(at: SpotTokens.chopBarrelFadeEnd) / 2
    }

    public func places(front: Double) -> [Place] {
        (0..<count).map { place(of: $0, front: front) }
    }

    public func place(of index: Int, front: Double) -> Place {
        let distance = front - Double(index)
        let away = abs(distance)
        let lift = Self.offset(at: away)
        let radius = SpotTokens.chopBarrelRadius
        let fade = (away - SpotTokens.chopBarrelFadeStart) / (SpotTokens.chopBarrelFadeEnd - SpotTokens.chopBarrelFadeStart)
        return Place(
            center: CGPoint(
                x: SpotTokens.chopGap + SpotTokens.chopTile / 2 - (radius - (radius * radius - lift * lift).squareRoot()),
                y: height / 2 + (distance < 0 ? -lift : lift)
            ),
            side: Self.side(at: away),
            opacity: min(max(1 - fade, 0), 1),
            focus: max(1 - away, 0)
        )
    }

    private static func offset(at away: Double) -> CGFloat {
        let whole = Int(away)
        let before = (0..<whole).reduce(CGFloat(0)) { $0 + gap(after: $1) }
        return before + gap(after: whole) * (away - Double(whole))
    }

    private static func gap(after step: Int) -> CGFloat {
        let touching = (side(at: Double(step)) + side(at: Double(step + 1))) / 2 + SpotTokens.chopBarrelMargin
        return touching * pow(SpotTokens.chopBarrelGap, max(Double(step) + 1 - SpotTokens.chopBarrelReach, 0))
    }

    private static func side(at away: Double) -> CGFloat {
        let reach = SpotTokens.chopBarrelReach
        let swell = (1 + cos(Double.pi * min(away, reach) / reach)) / 2
        let grown = SpotTokens.chopBarrelSide + (SpotTokens.chopTile - SpotTokens.chopBarrelSide) * swell
        return grown * pow(SpotTokens.chopBarrelShrink, max(away - reach, 0))
    }
}
