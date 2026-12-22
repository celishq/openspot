import CoreGraphics
import Foundation

public struct SkinTexture: Sendable {
    public struct Facts: Equatable, Sendable {
        public let coherence: Double
        public let spread: Double
        public let tone: Double
        public let detail: Double

        public init(coherence: Double, spread: Double, tone: Double, detail: Double) {
            self.coherence = coherence
            self.spread = spread
            self.tone = tone
            self.detail = detail
        }
    }

    private let pixels: [UInt8]
    private let side: Int
    private let aspect: Float
    private let wraps: Bool
    private let light: [Float]
    private let xx: [Float]
    private let xy: [Float]
    private let yy: [Float]

    public init(pixels: [UInt8], side: Int, aspect: Double, wraps: Bool) {
        self.pixels = pixels
        self.side = side
        self.aspect = Float(aspect)
        self.wraps = wraps
        let light = (0..<side * side).map { Float(pixels[$0 * 4]) * 0.3 + Float(pixels[$0 * 4 + 1]) * 0.59 + Float(pixels[$0 * 4 + 2]) * 0.11 }.map { $0 / 255 }
        self.light = light
        var xx = light, xy = light, yy = light
        let at = { (i: Int) in wraps ? (i + side) % side : min(max(i, 0), side - 1) }
        for y in 0..<side {
            for x in 0..<side {
                let dx = light[y * side + at(x + 1)] - light[y * side + at(x - 1)]
                let dy = light[at(y + 1) * side + x] - light[at(y - 1) * side + x]
                (xx[y * side + x], xy[y * side + x], yy[y * side + x]) = (dx * dx, dx * dy, dy * dy)
            }
        }
        let reach = max(side * 14 / 1024, 2)
        let raw = [xx, xy, yy]
        let smooth = SkinThreads.map(3) { Self.blurred(raw[$0], side, reach, wraps: wraps) }
        (self.xx, self.xy, self.yy) = (smooth[0], smooth[1], smooth[2])
    }

    public func lie(at x: Int, _ y: Int) -> SIMD2<Float> {
        let i = y * side + x
        let angle = 0.5 * atan2(2 * xy[i], xx[i] - yy[i]) + .pi / 2
        var lie = SIMD2<Float>(cos(angle) * aspect, sin(angle))
        lie /= max((lie * lie).sum().squareRoot(), 1e-5)
        return lie.y < 0 ? -lie : lie
    }

    private func certainty(at x: Int, _ y: Int) -> Float {
        let i = y * side + x
        let a = xx[i] - yy[i], b = 2 * xy[i], whole = xx[i] + yy[i]
        let coherence = whole > 1e-7 ? (a * a + b * b).squareRoot() / whole : 0
        return min(max((coherence - 0.35) / 0.3, 0.15), 1)
    }

    public var brightness: Double {
        Double(light.reduce(0, +)) / Double(light.count)
    }

    public var coherence: Double {
        var sum: Float = 0
        var count: Float = 0
        for i in stride(from: 0, to: side * side, by: 97) {
            let a = xx[i] - yy[i], b = 2 * xy[i], whole = xx[i] + yy[i]
            sum += whole > 1e-7 ? (a * a + b * b).squareRoot() / whole : 0
            count += 1
        }
        return Double(sum / max(count, 1))
    }

    public var facts: Facts {
        let cell = side / 4
        var details: [Float] = [], tones: [Float] = []
        for row in 0..<4 {
            for column in 0..<4 {
                var detail: Float = 0, tone: Float = 0, count: Float = 0
                for y in stride(from: row * cell, to: (row + 1) * cell, by: 5) {
                    for x in stride(from: column * cell, to: (column + 1) * cell, by: 5) {
                        detail += max(xx[y * side + x] + yy[y * side + x], 0).squareRoot()
                        tone += light[y * side + x]
                        count += 1
                    }
                }
                details.append(detail / max(count, 1))
                tones.append(tone / max(count, 1))
            }
        }
        let mean = details.reduce(0, +) / 16
        return Facts(
            coherence: coherence, spread: Double(Self.deviation(details) / max(mean, 1e-6)),
            tone: Double(Self.deviation(tones)), detail: Double(mean)
        )
    }

    public func atlas(isSoft: Bool) -> CGImage? {
        let scale = { @Sendable (reach: Int) in max(reach * side / 1024, 1) }
        let wide = Self.blurred(light, side, scale(10), wraps: wraps)
        let broad = isSoft ? [] : Self.blurred(light, side, scale(60), wraps: wraps)
        let fine = isSoft ? [] : Self.blurred(light, side, scale(2), wraps: wraps)
        var bytes = [UInt8](repeating: 255, count: side * side * 12)
        for i in 0..<side * side * 4 { bytes[i] = pixels[i] }
        for y in 0..<side {
            for x in 0..<side {
                let i = y * side + x, j = (side * side + i) * 4
                let lie = lie(at: x, y) * certainty(at: x, y)
                let height = isSoft ? (light[i] - wide[i]) * 2.6 + 0.5 : (fine[i] - broad[i]) * 1.6 + (light[i] - fine[i]) * 0.8 + 0.5
                bytes[j] = UInt8((lie.x * 0.5 + 0.5) * 255)
                bytes[j + 1] = UInt8((lie.y * 0.5 + 0.5) * 255)
                bytes[j + 2] = UInt8(min(max(height, 0), 1) * 255)
            }
        }
        let soft = SkinThreads.map(3) { channel in
            Self.blurred((0..<side * side).map { Float(pixels[$0 * 4 + channel]) }, side, scale(34), wraps: wraps)
        }
        for channel in 0..<3 {
            for i in 0..<side * side { bytes[(2 * side * side + i) * 4 + channel] = UInt8(min(max(soft[channel][i], 0), 255)) }
        }
        guard let space = CGColorSpace(name: CGColorSpace.sRGB), let data = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
        return CGImage(
            width: side, height: 3 * side, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: side * 4, space: space,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue), provider: data, decode: nil, shouldInterpolate: true, intent: .defaultIntent
        )
    }

    private static func deviation(_ values: [Float]) -> Float {
        let mean = values.reduce(0, +) / Float(values.count)
        return (values.map { ($0 - mean) * ($0 - mean) }.reduce(0, +) / Float(values.count)).squareRoot()
    }

    static func blurred(_ values: [Float], _ side: Int, _ reach: Int, wraps: Bool) -> [Float] {
        var from = values
        var to = values
        let place = (-reach - 1..<side + reach + 1).map { wraps ? ($0 % side + side) % side : min(max($0, 0), side - 1) }
        let first = reach + 1
        let share = 1 / Float(2 * reach + 1)
        place.withUnsafeBufferPointer { place in
            for _ in 0..<2 {
                for (step, jump) in [(1, side), (side, 1)] {
                    from.withUnsafeBufferPointer { from in
                        to.withUnsafeMutableBufferPointer { to in
                            for line in 0..<side {
                                let base = line &* jump
                                var sum: Float = 0
                                var i = -reach
                                while i <= reach {
                                    sum += from[base &+ place[i &+ first] &* step]
                                    i &+= 1
                                }
                                i = 0
                                while i < side {
                                    to[base &+ i &* step] = sum * share
                                    sum += from[base &+ place[i &+ reach &+ 1 &+ first] &* step] - from[base &+ place[i &- reach &+ first] &* step]
                                    i &+= 1
                                }
                            }
                        }
                    }
                    swap(&from, &to)
                }
            }
        }
        return from
    }
}
