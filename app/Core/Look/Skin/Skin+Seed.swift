import CoreGraphics

extension Skin {
    public static func seed(of id: String, span: CGFloat) -> CGPoint {
        let hash = id.unicodeScalars.reduce(UInt64(1469598103934665603)) { ($0 ^ UInt64($1.value)) &* 1099511628211 }
        return CGPoint(x: CGFloat(hash % 997) / 997 * span, y: CGFloat(hash / 997 % 991) / 991 * span)
    }
}
