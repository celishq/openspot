import CoreGraphics
import Foundation

public struct DockFlight: Equatable, Sendable {
    public let from: Double
    public let to: Double
    public let start: Double
    public let duration: Double
    public private(set) var take = 0
    private var arc: DockArc
    private var scale: CGFloat
    private var corner: CGSize
    private var lean = DockPose(offset: .zero, scale: 0)
    private var leanStart: Double

    public init(isOpen: Bool, at time: Double, toward pane: DockFrame, home: CGSize, after last: DockFlight? = nil) {
        to = isOpen ? 1 : 0
        from = last?.progress(at: time) ?? 1 - to
        start = time
        duration = MotionTokens.dock * abs(to - from)
        arc = DockArc(from: home)
        scale = pane.scale
        corner = Self.topLeft(of: pane)
        leanStart = from
        if let last { lean = Self.gap(from: last.place(at: from), to: place(at: from)) }
    }

    public func progress(at time: Double) -> Double {
        guard duration > 0 else { return to }
        return from + (to - from) * DockTiming.progress(at: (time - start) / duration)
    }

    public mutating func retarget(toward pane: DockFrame, home: CGSize, at time: Double) {
        let progress = progress(at: time)
        let before = place(at: progress)
        arc = DockArc(from: home)
        scale = pane.scale
        corner = Self.topLeft(of: pane)
        lean = DockPose(offset: .zero, scale: 0)
        leanStart = progress
        lean = Self.gap(from: before, to: place(at: progress))
        take += 1
    }

    public func poses(origin: CGPoint) -> [CGAffineTransform] {
        let laidOut = Self.transform(of: pose(at: to)).inverted()
        let toPanel = CGAffineTransform(translationX: -origin.x, y: -origin.y)
        let toWindow = CGAffineTransform(translationX: origin.x, y: origin.y)
        return (0...DockArc.steps).map { step in
            let progress = from + (to - from) * Double(step) / Double(DockArc.steps)
            return toPanel.concatenating(laidOut).concatenating(Self.transform(of: pose(at: progress))).concatenating(toWindow)
        }
    }

    func place(at progress: Double) -> DockPose {
        let pose = pose(at: progress)
        return DockPose(offset: CGSize(width: corner.width + pose.offset.width, height: corner.height + pose.offset.height), scale: pose.scale)
    }

    private func pose(at progress: Double) -> DockPose {
        let base = arc.pose(at: progress, scale: scale)
        let share = CGFloat(weight(at: progress))
        return DockPose(
            offset: CGSize(width: base.offset.width + lean.offset.width * share, height: base.offset.height + lean.offset.height * share),
            scale: base.scale + lean.scale * share
        )
    }

    private func weight(at progress: Double) -> Double {
        guard leanStart != to else { return 0 }
        return min(max((progress - to) / (leanStart - to), 0), 1)
    }

    private static func topLeft(of pane: DockFrame) -> CGSize {
        CGSize(width: pane.frame.minX, height: -pane.frame.maxY)
    }

    private static func gap(from before: DockPose, to after: DockPose) -> DockPose {
        DockPose(offset: CGSize(width: before.offset.width - after.offset.width, height: before.offset.height - after.offset.height), scale: before.scale - after.scale)
    }

    private static func transform(of pose: DockPose) -> CGAffineTransform {
        CGAffineTransform(scaleX: pose.scale, y: pose.scale).concatenating(CGAffineTransform(translationX: pose.offset.width, y: pose.offset.height))
    }
}
