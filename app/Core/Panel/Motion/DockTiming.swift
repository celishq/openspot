import Foundation

public enum DockTiming {
    public static func progress(at time: Double) -> Double {
        guard time > 0 else { return 0 }
        guard time < 1 else { return 1 }
        let curve = MotionTokens.dockCurve
        var low = 0.0
        var high = 1.0
        for _ in 0..<40 {
            let middle = (low + high) / 2
            if point(middle, curve.x1, curve.x2) < time { low = middle } else { high = middle }
        }
        return point((low + high) / 2, curve.y1, curve.y2)
    }

    private static func point(_ s: Double, _ first: Double, _ second: Double) -> Double {
        let rest = 1 - s
        return 3 * rest * rest * s * first + 3 * rest * s * s * second + s * s * s
    }
}
