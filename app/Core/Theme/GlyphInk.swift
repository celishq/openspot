import CoreGraphics

public struct GlyphInk: Equatable, Sendable {
    public let size: CGSize
    public let centre: CGPoint?

    public init(alpha: [UInt8], width: Int, height: Int) {
        var weight = 0.0, sumX = 0.0, sumY = 0.0
        for y in 0..<height {
            for x in 0..<width {
                let a = Double(alpha[y * width + x])
                weight += a
                sumX += a * (Double(x) + 0.5)
                sumY += a * (Double(y) + 0.5)
            }
        }
        size = CGSize(width: width, height: height)
        centre = weight > 0 ? CGPoint(x: sumX / weight, y: sumY / weight) : nil
    }

    public func centring(in box: CGFloat) -> CGSize {
        guard let centre, size.width > 0, size.height > 0 else { return .zero }
        let scale = box / max(size.width, size.height)
        return CGSize(width: (size.width / 2 - centre.x) * scale, height: (size.height / 2 - centre.y) * scale)
    }
}
