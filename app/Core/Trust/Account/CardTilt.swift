import Foundation

public final class CardTilt {
    private var now = CGPoint.zero

    public init() {}

    public static func pointer(at point: CGPoint, center: CGPoint, reach: CGSize) -> CGPoint {
        CGPoint(x: min(max((point.x - center.x) / reach.width, -1), 1), y: min(max((point.y - center.y) / reach.height, -1), 1))
    }

    public static func pointer(at point: CGPoint, side: CGFloat) -> CGPoint {
        pointer(at: point, center: CGPoint(x: side / 2, y: side / 2), reach: CGSize(width: side / 2, height: side / 2))
    }

    public func next(toward pointer: CGPoint?, at time: Double) -> CGPoint {
        let reach = MotionTokens.cardSwayReach, speed = MotionTokens.cardSwaySpeed
        let goal = pointer ?? CGPoint(x: sin(time * speed.x) * reach.x, y: sin(time * speed.y) * reach.y)
        let rate = pointer == nil ? MotionTokens.cardDrift : MotionTokens.cardFollow
        now = CGPoint(x: now.x + (goal.x - now.x) * rate, y: now.y + (goal.y - now.y) * rate)
        return now
    }
}
