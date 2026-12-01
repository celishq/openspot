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
    public let height: CGFloat

    public init(count: Int) {
        self.count = count
        let room = count > 1 ? Self.side(at: 1) + SpotTokens.chopBarrelMargin + SpotTokens.chopBarrelPile : SpotTokens.chopGap
        height = SpotTokens.chopTile + room * 2
    }

    public var owner: Double {
        Double(max(count - 1, 0))
    }

    public func places(front: Double) -> [Place] {
        (0..<count).map { place(of: $0, front: front) }
    }

    public func place(of index: Int, front: Double) -> Place {
        let distance = front - Double(index)
        let away = abs(distance)
        let side = Self.side(at: away)
        let far = distance > 0 ? front : owner - front
        let lift = min(offset(at: away, far: far), height / 2 - side / 2)
        let radius = SpotTokens.chopBarrelRadius
        return Place(
            center: CGPoint(
                x: SpotTokens.chopGap + SpotTokens.chopTile / 2 - (radius - (radius * radius - lift * lift).squareRoot()),
                y: height / 2 + (distance < 0 ? -lift : lift)
            ),
            side: side,
            opacity: pow(SpotTokens.chopBarrelFade, max(away - SpotTokens.chopBarrelReach, 0)),
            focus: max(1 - away, 0)
        )
    }

    public func front(from start: Double, dragged distance: CGFloat) -> Double {
        let pulled = start - Double(distance / SpotTokens.chopBarrelStep)
        if pulled < 0 { return pulled * SpotTokens.chopBarrelStretch }
        if pulled > owner { return owner + (pulled - owner) * SpotTokens.chopBarrelStretch }
        return pulled
    }

    public func nearest(to front: Double) -> Int {
        Int(min(max(front, 0), owner).rounded())
    }

    private func offset(at away: Double, far: Double) -> CGFloat {
        let near = Self.natural(at: 1)
        guard away > 1, far > 1 else { return Self.natural(at: away) }
        let room = height / 2 - Self.side(at: far) / 2 - near
        let fit = room / (Self.natural(at: far) - near)
        let squeeze = 1 + (fit - 1) * min(far - 1, 1)
        return near + squeeze * (Self.natural(at: away) - near)
    }

    private static func natural(at away: Double) -> CGFloat {
        let whole = Int(away)
        let before = (0..<whole).reduce(CGFloat(0)) { $0 + gap(after: $1) }
        return before + gap(after: whole) * (away - Double(whole))
    }

    private static func gap(after step: Int) -> CGFloat {
        let touching = (side(at: Double(step)) + side(at: Double(step + 1))) / 2 + SpotTokens.chopBarrelMargin
        return touching * pow(SpotTokens.chopBarrelGap, max(Double(step) - 1, 0))
    }

    private static func side(at away: Double) -> CGFloat {
        let reach = SpotTokens.chopBarrelReach
        let swell = (1 + cos(Double.pi * min(away, reach) / reach)) / 2
        let grown = SpotTokens.chopBarrelSide + (SpotTokens.chopTile - SpotTokens.chopBarrelSide) * swell
        return grown * pow(SpotTokens.chopBarrelShrink, max(away - reach, 0))
    }
}
