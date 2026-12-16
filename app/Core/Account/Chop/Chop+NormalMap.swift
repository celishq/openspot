import CoreGraphics

extension Chop {
    private static let normalSide = 160
    private static let softPasses = 3
    private static let shapeSlope = 4.0
    private static let heightSlope = 8.0
    private static let leastSlopeDepth = 0.2

    public func normalMap(of relief: CGImage) -> CGImage? {
        let side = Self.normalSide
        guard let context = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.draw(relief, in: CGRect(x: 0, y: 0, width: side, height: side))
        guard let pixels = context.data?.assumingMemoryBound(to: UInt8.self) else { return nil }
        var height = [Double](repeating: 0, count: side * side)
        for at in 0..<side * side {
            let pixel = pixels + at * 4
            height[at] = reliefIsShape ? Double(pixel[3]) / 255 : (Double(pixel[0]) * 0.3 + Double(pixel[1]) * 0.59 + Double(pixel[2]) * 0.11) / 255
        }
        if reliefIsShape {
            for _ in 0..<Self.softPasses {
                var soft = height
                for y in 1..<side - 1 {
                    for x in 1..<side - 1 {
                        var sum = 0.0
                        for dy in -1...1 { for dx in -1...1 { sum += height[(y + dy) * side + x + dx] } }
                        soft[y * side + x] = sum / 9
                    }
                }
                height = soft
            }
        }
        let strength = (reliefIsShape ? Self.shapeSlope : Self.heightSlope) * max(depth, Self.leastSlopeDepth) * (self.relief == .pressed ? -1 : 1)
        for y in 0..<side {
            for x in 0..<side {
                let left = height[y * side + max(x - 1, 0)], right = height[y * side + min(x + 1, side - 1)]
                let above = height[max(y - 1, 0) * side + x], below = height[min(y + 1, side - 1) * side + x]
                let nx = (left - right) * strength, ny = (below - above) * strength
                let length = (nx * nx + ny * ny + 1).squareRoot()
                let pixel = pixels + (y * side + x) * 4
                pixel[0] = UInt8((nx / length * 0.5 + 0.5) * 255)
                pixel[1] = UInt8((ny / length * 0.5 + 0.5) * 255)
                pixel[2] = UInt8((1 / length * 0.5 + 0.5) * 255)
                pixel[3] = 255
            }
        }
        return context.makeImage()
    }
}
