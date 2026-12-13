import CoreGraphics
import Foundation

public struct DockArc: Equatable, Sendable {
    public var from: CGSize

    public init(from: CGSize) {
        self.from = from
    }

    public func offset(at progress: Double) -> CGSize {
        let t = CGFloat(progress)
        let rest = 1 - t
        let bend = control
        return CGSize(
            width: rest * rest * from.width + 2 * rest * t * bend.width,
            height: rest * rest * from.height + 2 * rest * t * bend.height
        )
    }

    public static let steps = 32

    func pose(at progress: Double, scale: CGFloat) -> CGAffineTransform {
        let size = 1 + (scale - 1) * CGFloat(progress)
        let place = offset(at: progress)
        return CGAffineTransform(scaleX: size, y: size).concatenating(CGAffineTransform(translationX: place.width, y: place.height))
    }

    private var control: CGSize {
        let reach = hypot(from.width, from.height) * CGFloat(MotionTokens.dockBend)
        return CGSize(width: from.width / 2, height: from.height / 2 + reach)
    }
}
