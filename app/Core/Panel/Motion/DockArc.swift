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

    public func clip(from start: CGRect, to end: CGRect, at progress: Double) -> CGRect {
        let t = CGFloat(progress)
        let bow = self.bow(at: progress)
        return CGRect(
            x: start.minX + (end.minX - start.minX) * t + bow.width,
            y: start.minY + (end.minY - start.minY) * t + bow.height,
            width: start.width + (end.width - start.width) * t,
            height: start.height + (end.height - start.height) * t
        )
    }

    func bow(at progress: Double) -> CGSize {
        let point = offset(at: progress)
        let rest = 1 - CGFloat(progress)
        return CGSize(width: point.width - from.width * rest, height: point.height - from.height * rest)
    }

    private var control: CGSize {
        let length = hypot(from.width, from.height)
        guard length > 0 else { return .zero }
        var normal = CGSize(width: -from.height / length, height: from.width / length)
        if normal.height > 0 || normal.height == 0 && normal.width < 0 { normal = CGSize(width: -normal.width, height: -normal.height) }
        let reach = length * CGFloat(MotionTokens.dockBend)
        return CGSize(width: from.width / 2 + normal.width * reach, height: from.height / 2 + normal.height * reach)
    }
}
