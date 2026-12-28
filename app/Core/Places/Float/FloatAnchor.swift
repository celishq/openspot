import CoreGraphics

public enum FloatAnchor: Equatable, Sendable {
    case pointer(CGPoint)
    case menuItem(CGRect)
    case caret(CGRect)
}
