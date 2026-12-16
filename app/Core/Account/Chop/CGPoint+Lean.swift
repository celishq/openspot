import CoreGraphics

extension CGPoint {
    public static func lean(toward pointer: CGPoint, side: CGFloat) -> CGPoint {
        let half = side / 2
        return CGPoint(x: min(max((pointer.x - half) / half, -1), 1), y: min(max((pointer.y - half) / half, -1), 1))
    }
}
