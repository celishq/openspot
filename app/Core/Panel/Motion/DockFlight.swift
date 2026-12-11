import CoreGraphics
import Foundation

public struct DockFlight: Equatable, Sendable {
    public let isOpen: Bool
    public let start: Double
    public let duration = MotionTokens.dock
    private let arc: DockArc
    private let scale: CGFloat

    public init(isOpen: Bool, at time: Double, from rest: CGRect, toward pane: DockFrame) {
        self.isOpen = isOpen
        start = time
        arc = DockArc(from: CGSize(width: rest.minX - pane.frame.minX, height: pane.frame.maxY - rest.maxY))
        scale = pane.scale
    }

    public func poses(origin: CGPoint) -> [CGAffineTransform] {
        let home = arc.pose(at: 0, scale: scale)
        let laidOut = Self.transform(of: home).inverted()
        let toPanel = CGAffineTransform(translationX: home.offset.width - origin.x, y: home.offset.height - origin.y)
        let toWindow = toPanel.inverted()
        return (0...DockArc.steps).map { step in
            let share = Double(step) / Double(DockArc.steps)
            let progress = isOpen ? share : 1 - share
            return toPanel.concatenating(laidOut).concatenating(Self.transform(of: arc.pose(at: progress, scale: scale))).concatenating(toWindow)
        }
    }

    private static func transform(of pose: DockPose) -> CGAffineTransform {
        CGAffineTransform(scaleX: pose.scale, y: pose.scale).concatenating(CGAffineTransform(translationX: pose.offset.width, y: pose.offset.height))
    }
}
