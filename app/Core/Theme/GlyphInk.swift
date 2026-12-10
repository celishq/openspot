import CoreGraphics

public struct GlyphInk: Equatable, Sendable {
    public let size: CGSize
    public let ink: CGRect

    public init(alpha: [UInt8], width: Int, height: Int) {
        var minX = width, maxX = -1, minY = height, maxY = -1
        for y in 0..<height {
            for x in 0..<width where alpha[y * width + x] > 76 {
                minX = min(minX, x)
                maxX = max(maxX, x)
                minY = min(minY, y)
                maxY = max(maxY, y)
            }
        }
        size = CGSize(width: width, height: height)
        ink = maxX < 0 ? .zero : CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
    }

    public func centring(in box: CGFloat) -> CGSize {
        guard ink != .zero, size.width > 0, size.height > 0 else { return .zero }
        let scale = box / max(size.width, size.height)
        return CGSize(width: (size.width / 2 - ink.midX) * scale, height: (size.height / 2 - ink.midY) * scale)
    }
}
