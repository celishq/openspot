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

    public func flight(from start: Double, to end: Double, scale: CGFloat, origin: CGPoint) -> [CGAffineTransform] {
        let laidOut = pose(at: end, scale: scale).inverted()
        let toPanel = CGAffineTransform(translationX: -origin.x, y: -origin.y)
        let toWindow = CGAffineTransform(translationX: origin.x, y: origin.y)
        return (0...Self.steps).map { step in
            let progress = start + (end - start) * Double(step) / Double(Self.steps)
            return toPanel.concatenating(laidOut).concatenating(pose(at: progress, scale: scale)).concatenating(toWindow)
        }
    }

    private func pose(at progress: Double, scale: CGFloat) -> CGAffineTransform {
        let size = 1 + (scale - 1) * CGFloat(progress)
        let shift = offset(at: progress)
        return CGAffineTransform(scaleX: size, y: size).concatenating(CGAffineTransform(translationX: shift.width, y: shift.height))
    }

    private var control: CGSize {
        let reach = hypot(from.width, from.height) * CGFloat(MotionTokens.dockBend)
        return CGSize(width: from.width / 2, height: from.height / 2 + reach)
    }
}
