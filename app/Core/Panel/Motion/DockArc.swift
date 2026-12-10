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

    private var control: CGSize {
        let reach = hypot(from.width, from.height) * CGFloat(MotionTokens.dockBend)
        return CGSize(width: from.width / 2, height: from.height / 2 + reach)
    }
}
