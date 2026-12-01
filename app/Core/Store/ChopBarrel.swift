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
    public let height = (SpotTokens.chopBarrelLanePad + SpotTokens.chopBarrelSide + SpotTokens.chopBarrelLaneGap) * 2 + SpotTokens.chopBarrelLinesHeight

    public init(count: Int) {
        self.count = count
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
        let point = point(at: length(at: away))
        let fade = (away - SpotTokens.chopBarrelFadeStart) / (SpotTokens.chopBarrelFadeEnd - SpotTokens.chopBarrelFadeStart)
        let swell = (1 + cos(Double.pi * min(away, 1))) / 2
        return Place(
            center: CGPoint(x: point.x, y: height / 2 + (distance < 0 ? -point.y : point.y)),
            side: SpotTokens.chopBarrelSide + (SpotTokens.chopTile - SpotTokens.chopBarrelSide) * swell,
            opacity: min(max(1 - fade, 0), 1),
            focus: max(1 - away, 0)
        )
    }

    public func front(from start: Double, dragged distance: CGFloat) -> Double {
        let pulled = start + (distance < 0 ? -1 : 1) * away(along: abs(distance))
        if pulled < 0 { return pulled * SpotTokens.chopBarrelStretch }
        if pulled > owner { return owner + (pulled - owner) * SpotTokens.chopBarrelStretch }
        return pulled
    }

    public func settle(from start: Double, flung distance: CGFloat) -> Int {
        nearest(to: front(from: start, dragged: distance))
    }

    public func linesOpacity(of index: Int, front: Double) -> Double {
        let away = abs(min(max(front, 0), owner) - Double(index))
        return min(max((0.5 - away) / SpotTokens.chopBarrelLinesFade + 0.5, 0), 1)
    }

    public func nearest(to front: Double) -> Int {
        Int(min(max(front, 0), owner).rounded())
    }

    private func away(along distance: CGFloat) -> Double {
        let first = curve + SpotTokens.chopBarrelLead
        guard distance > first else { return distance / first }
        var low = 1.0
        var high = 1 + Double(distance - first) / Double(SpotTokens.chopBarrelSide * SpotTokens.chopBarrelFloorShare)
        for _ in 0..<60 {
            let middle = (low + high) / 2
            if length(at: middle) < distance { low = middle } else { high = middle }
        }
        return (low + high) / 2
    }

    private var radius: CGFloat {
        height / 2 - SpotTokens.chopBarrelLanePad - SpotTokens.chopBarrelSide / 2
    }

    private var curve: CGFloat {
        CGFloat.pi * radius / 2
    }

    private func length(at away: Double) -> CGFloat {
        guard away > 1 else { return (curve + SpotTokens.chopBarrelLead) * away }
        let steps = away - 1
        let floor = SpotTokens.chopBarrelSide * SpotTokens.chopBarrelFloorShare
        let step = SpotTokens.chopBarrelSide * SpotTokens.chopBarrelStepShare - floor
        let closer = SpotTokens.chopBarrelCloser
        return curve + SpotTokens.chopBarrelLead + floor * steps + step * (1 - pow(closer, steps)) / (1 - closer)
    }

    private func point(at length: CGFloat) -> CGPoint {
        let left = SpotTokens.chopGap + SpotTokens.chopTile / 2
        guard length > curve else {
            let angle = length / radius
            return CGPoint(x: left + radius - radius * cos(angle), y: radius * sin(angle))
        }
        return CGPoint(x: left + radius + length - curve, y: radius)
    }
}
