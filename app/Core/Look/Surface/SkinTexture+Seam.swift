import Foundation

extension SkinTexture {
    public static func sewn(_ pixels: [UInt8], from: Int, to: Int) -> [UInt8] {
        let channels = SkinThreads.map(3) { channel in (0..<from * from).map { Float(pixels[$0 * 4 + channel]) } }
        let soft = SkinThreads.map(3) { blurred(channels[$0], from, max(from * 26 / 1250, 1), wraps: false) }
        let across = Strip(channels: channels, soft: soft, width: from, height: from).sewn(to: to, meetsItself: false)
        let down = across.turned.sewn(to: to, meetsItself: true).turned
        var bytes = [UInt8](repeating: 255, count: to * to * 4)
        for i in 0..<to * to {
            for channel in 0..<3 { bytes[i * 4 + channel] = UInt8(min(max(down.channels[channel][i], 0), 255)) }
        }
        return bytes
    }

    private struct Strip {
        let channels: [[Float]]
        let soft: [[Float]]
        let width: Int
        let height: Int

        var turned: Strip {
            let turn = { (values: [Float]) in
                var out = values
                for y in 0..<height {
                    for x in 0..<width { out[x * height + y] = values[y * width + x] }
                }
                return out
            }
            return Strip(channels: channels.map(turn), soft: soft.map(turn), width: height, height: width)
        }

        func sewn(to: Int, meetsItself: Bool) -> Strip {
            let band = width - to
            let cost = cost(band: band, to: to)
            var seam = path(cost, band: band, through: nil)
            if meetsItself { seam = path(cost, band: band, through: seam[height / 2]) }
            var out = channels.map { _ in [Float](repeating: 0, count: to * height) }
            var outSoft = out
            for y in 0..<height {
                for x in 0..<to {
                    for channel in 0..<3 {
                        let b = channels[channel][y * width + x], bSoft = soft[channel][y * width + x]
                        guard x < band else {
                            (out[channel][y * to + x], outSoft[channel][y * to + x]) = (b, bSoft)
                            continue
                        }
                        let a = channels[channel][y * width + x + to], aSoft = soft[channel][y * width + x + to]
                        let blend = min(max((Float(x - seam[y]) + 3) / 6, 0), 1)
                        let raw = Float(x) / Float(band), ease = raw * raw * (3 - 2 * raw)
                        let level = aSoft + (bSoft - aSoft) * ease
                        out[channel][y * to + x] = level + (a - aSoft) + ((b - bSoft) - (a - aSoft)) * blend
                        outSoft[channel][y * to + x] = level
                    }
                }
            }
            return Strip(channels: out, soft: outSoft, width: to, height: height)
        }

        private func cost(band: Int, to: Int) -> [Float] {
            var cost = [Float](repeating: 0, count: band * height)
            for y in 0..<height {
                for x in 0..<band {
                    var sum: Float = 0
                    for channel in 0..<3 {
                        let a = channels[channel][y * width + x + to] - soft[channel][y * width + x + to]
                        let b = channels[channel][y * width + x] - soft[channel][y * width + x]
                        sum += (a - b) * (a - b)
                    }
                    cost[y * band + x] = sum
                }
            }
            return cost
        }

        private func path(_ cost: [Float], band: Int, through fixed: Int?) -> [Int] {
            var sum = cost
            if let fixed {
                for x in 0..<band where x != fixed { sum[x] = .greatestFiniteMagnitude / 4 }
            }
            for y in 1..<height {
                for x in 0..<band {
                    var best = sum[(y - 1) * band + x]
                    if x > 0 { best = min(best, sum[(y - 1) * band + x - 1]) }
                    if x < band - 1 { best = min(best, sum[(y - 1) * band + x + 1]) }
                    sum[y * band + x] += best
                }
            }
            let last = (height - 1) * band
            let margin = min(12, band / 4)
            var x = fixed ?? (margin..<band - margin).min { sum[last + $0] < sum[last + $1] } ?? band / 2
            var path = [Int](repeating: x, count: height)
            for y in stride(from: height - 1, through: 1, by: -1) {
                path[y] = x
                x = [x, x - 1, x + 1].filter { $0 >= 0 && $0 < band }.min { sum[(y - 1) * band + $0] < sum[(y - 1) * band + $1] } ?? x
            }
            path[0] = x
            return path
        }
    }
}
