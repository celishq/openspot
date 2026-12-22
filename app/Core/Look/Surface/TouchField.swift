import CoreGraphics
import Foundation

public struct TouchField: Sendable {
    public private(set) var columns = 0
    public private(set) var rows = 0
    public let size: CGSize
    public private(set) var peak: Float = 0
    private let cell: Float
    private var a: [Float]
    private var b: [Float]
    private var va: [Float]
    private var vb: [Float]
    private var ra: [Float]
    private var rb: [Float]
    private var na: [Float]
    private var nb: [Float]
    private let locks: [Float]

    public init(size: CGSize) {
        self.size = size
        cell = size.width * size.height > 60000 ? 6 : 4
        let columns = max(Int(Float(size.width) / cell) + 1, 4), rows = max(Int(Float(size.height) / cell) + 1, 4)
        (self.columns, self.rows) = (columns, rows)
        let still = [Float](repeating: 0, count: columns * rows)
        (a, b, va, vb, ra, rb, na, nb) = (still, still, still, still, still, still, still, still)
        let cell = cell
        locks = (0..<columns * rows).map { Self.lock(Float($0 % columns) * cell, Float($0 / columns) * cell) }
    }

    public var values: [Float] {
        guard peak > 0 else { return [0, 0] }
        var values = [Float](repeating: 0, count: 2 * a.count)
        for k in a.indices { (values[2 * k], values[2 * k + 1]) = (a[k], b[k]) }
        return values
    }

    public func value(at point: CGPoint) -> SIMD2<Float> {
        let x = min(max(Int((Float(point.x) / Float(size.width) * Float(columns - 1)).rounded()), 0), columns - 1)
        let y = min(max(Int((Float(point.y) / Float(size.height) * Float(rows - 1)).rounded()), 0), rows - 1)
        return SIMD2(a[y * columns + x], b[y * columns + x])
    }

    public var reach: Float { a.indices.map { (a[$0] * a[$0] + b[$0] * b[$0]).squareRoot() }.max() ?? 0 }
    public var along: Float { a.map(abs).max() ?? 0 }
    public var across: Float { b.map(abs).max() ?? 0 }

    private func spots(around point: CGPoint, _ radius: Float, _ body: (Int, Float, Float, Float) -> Void) {
        let px = Float(point.x), py = Float(point.y), far = radius * 2.2
        let sx = Float(size.width) / Float(columns - 1), sy = Float(size.height) / Float(rows - 1)
        let x0 = max(0, Int((px - far) / sx)), x1 = min(columns - 1, Int((px + far) / sx) + 1)
        let y0 = max(0, Int((py - far) / sy)), y1 = min(rows - 1, Int((py + far) / sy) + 1)
        guard x0 <= x1, y0 <= y1 else { return }
        for y in y0...y1 {
            for x in x0...x1 {
                let dx = Float(x) * sx - px, dy = Float(y) * sy - py
                let weight = exp(-(dx * dx + dy * dy) / (radius * radius))
                if weight > 0.01 { body(y * columns + x, dx, dy, weight) }
            }
        }
    }

    public mutating func strokeWater(from: CGPoint, to: CGPoint, strength: Float) {
        let dx = Float(to.x - from.x), dy = Float(to.y - from.y), length = (dx * dx + dy * dy).squareRoot()
        guard length > 0.01, strength > 0 else { return }
        let radius = 4.5 + 3 * strength, count = max(1, Int(length / 3)), ux = dx / length, uy = dy / length
        let gain = min(length / Float(count), 3) * 9 * strength
        var kicks = va
        for step in 1...count {
            let share = CGFloat(step) / CGFloat(count)
            let point = CGPoint(x: from.x + (to.x - from.x) * share, y: from.y + (to.y - from.y) * share)
            spots(around: point, radius) { k, x, y, weight in kicks[k] += gain * (x * ux + y * uy) / radius * weight }
        }
        va = kicks
        peak = max(peak, 0.01)
    }

    public mutating func dropWater(at point: CGPoint, strength: Float) {
        var kicks = va
        spots(around: point, 6 + 4 * strength) { k, _, _, weight in kicks[k] -= 26 * strength * weight }
        va = kicks
        peak = max(peak, 0.01)
    }

    public mutating func strokeHair(from: CGPoint, to: CGPoint, time: Float, strength: Float, sunk: Float, limit: Float, airy: Float) {
        let dx = Float(to.x - from.x), dy = Float(to.y - from.y), step = (dx * dx + dy * dy).squareRoot()
        guard step > 0.004, strength > 0 else { return }
        let vx = dx / time, vy = dy / time, speed = step / time, ux = dx / step, uy = dy / step
        let quick = min(speed / 420, 1)
        let radius = (3 + 14 * strength) * (0.45 + 0.55 * quick) * (0.25 + 0.75 * sunk)
        let kick = 1 + (0.07 - 1) * airy
        let grip = min(0.7, 0.55 * strength + 0.02) * (0.4 + 0.6 * sunk) * (1 + (0.10 - 1) * airy)
        var nextA = va, nextB = vb
        spots(around: to, radius) { k, x, y, weight in
            let hold = 0.55 + 0.9 * locks[k], lean = (a[k] * a[k] + b[k] * b[k]).squareRoot()
            let slip = max(0, 1 - lean / (limit * (0.55 + 0.6 * locks[k])))
            let take = min(weight * grip * hold * slip, 0.8)
            let side = -x * uy + y * ux
            let part = min(speed, 500) * (0.07 + 0.23 * airy) * weight * strength * hold * (side / radius) * slip * kick
            nextA[k] += (vx - nextA[k]) * take - uy * part
            nextB[k] += (vy - nextB[k]) * take + ux * part
        }
        (va, vb) = (nextA, nextB)
        peak = max(peak, 0.05)
    }

    public mutating func pressHair(at point: CGPoint, time: Float, strength: Float, airy: Float) {
        let force = 5200 * strength * time * (1 + (0.06 - 1) * airy)
        var nextA = va, nextB = vb
        spots(around: point, 4 + 18 * strength) { k, x, y, weight in
            let far = max((x * x + y * y).squareRoot(), 2)
            nextA[k] += x / far * weight * force
            nextB[k] += y / far * weight * force
        }
        (va, vb) = (nextA, nextB)
        peak = max(peak, 0.05)
    }

    public mutating func stepWater(_ time: Float) {
        guard peak > 0 else { return }
        let speed = Float(95 * 95) / (cell * cell) * time, calm = exp(-1.6 * time)
        var top: Float = 0
        let columns = columns, rows = rows
        va.withUnsafeMutableBufferPointer { va in
            a.withUnsafeMutableBufferPointer { a in
                for y in 0..<rows {
                    for x in 0..<columns {
                        let k = y &* columns &+ x, h = a[k]
                        let left = x > 0 ? a[k &- 1] : h, right = x < columns &- 1 ? a[k &+ 1] : h
                        let up = y > 0 ? a[k &- columns] : h, down = y < rows &- 1 ? a[k &+ columns] : h
                        va[k] = (va[k] + (left + right + up + down - 4 * h) * speed) * calm
                    }
                }
                for k in 0..<a.count {
                    a[k] = min(max(a[k] + va[k] * time, -1.4), 1.4) * (1 - 0.25 * time)
                    top = max(top, abs(a[k]), abs(va[k]) * 0.03)
                }
            }
        }
        peak = top < 0.004 ? 0 : top
        if peak == 0 { still() }
    }

    public mutating func stepHair(_ time: Float, airy: Float, limit: Float) {
        guard peak > 0 else { return }
        let drag = 60 * pow(1.7 / 60, airy), stiff = drag * drag / 4 * (0.45 + 0.45 * airy)
        let calm = exp(-drag * time), spread = (40 + 620 * airy) * time / (cell * cell)
        let fade = exp(-time / (0.9 * (0.4 + 0.6 * (1 - airy))))
        let columns = columns, rows = rows
        spreadOut(&na, from: a, columns, rows, spread)
        spreadOut(&nb, from: b, columns, rows, spread)
        var top: Float = 0
        for k in a.indices {
            a[k] = na[k]
            b[k] = nb[k]
            if a[k] == 0, b[k] == 0, va[k] == 0, vb[k] == 0 { continue }
            let lock = locks[k], own = stiff * (0.75 + 0.5 * lock * (1 - airy))
            let turn = (lock - 0.5) * 9 * airy * time, x = va[k], y = vb[k]
            va[k] = (x - y * turn - own * (a[k] - ra[k]) * time) * calm
            vb[k] = (y + x * turn - own * (b[k] - rb[k]) * time) * calm
            a[k] += va[k] * time
            b[k] += vb[k] * time
            let lean = (a[k] * a[k] + b[k] * b[k]).squareRoot()
            if lean > limit {
                let share = limit / lean
                (a[k], b[k], va[k], vb[k]) = (a[k] * share, b[k] * share, va[k] * share, vb[k] * share)
            }
            let set = min(max(0, lean / limit - 0.15) * 26 * time * (1 - airy) * (0.5 + lock), 1)
            ra[k] = (ra[k] + (a[k] * 0.72 - ra[k]) * set) * fade
            rb[k] = (rb[k] + (b[k] * 0.72 - rb[k]) * set) * fade
            let pace = (va[k] * va[k] + vb[k] * vb[k]).squareRoot()
            top = max(top, lean, pace * 0.02)
            if lean < 0.03, pace < 0.5 { (a[k], b[k], va[k], vb[k], ra[k], rb[k]) = (0, 0, 0, 0, 0, 0) }
        }
        peak = top < 0.03 ? 0 : top
        if peak == 0 { still() }
    }

    private func spreadOut(_ out: inout [Float], from values: [Float], _ columns: Int, _ rows: Int, _ share: Float) {
        values.withUnsafeBufferPointer { v in
            out.withUnsafeMutableBufferPointer { out in
                for y in 0..<rows {
                    for x in 0..<columns {
                        let k = y &* columns &+ x
                        let sides = v[x > 0 ? k &- 1 : k] + v[x < columns &- 1 ? k &+ 1 : k] + v[y > 0 ? k &- columns : k] + v[y < rows &- 1 ? k &+ columns : k]
                        out[k] = v[k] + (sides - 4 * v[k]) * share
                    }
                }
            }
        }
    }

    private mutating func still() {
        for k in a.indices { (a[k], b[k], va[k], vb[k], ra[k], rb[k]) = (0, 0, 0, 0, 0, 0) }
    }

    private static func lock(_ x: Float, _ y: Float) -> Float {
        0.6 * noise(x / 10, y / 10) + 0.4 * noise(x / 5 + 40, y / 5 + 9)
    }

    private static func noise(_ x: Float, _ y: Float) -> Float {
        let i = Int(x.rounded(.down)), j = Int(y.rounded(.down))
        var u = x - Float(i), v = y - Float(j)
        u = u * u * (3 - 2 * u)
        v = v * v * (3 - 2 * v)
        return (grain(i, j) * (1 - u) + grain(i + 1, j) * u) * (1 - v) + (grain(i, j + 1) * (1 - u) + grain(i + 1, j + 1) * u) * v
    }

    private static func grain(_ x: Int, _ y: Int) -> Float {
        var v = UInt32(truncatingIfNeeded: x &* 374761393 &+ y &* 668265263)
        v = (v ^ (v >> 13)) &* 1274126177
        return Float((v ^ (v >> 16)) & 0xffff) / 65535
    }
}
