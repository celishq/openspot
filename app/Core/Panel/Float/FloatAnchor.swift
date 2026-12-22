import CoreGraphics

public enum FloatAnchor: Equatable, Sendable {
    case pointer(CGPoint)
    case menuItem(CGRect)
    case caret(CGRect)

    public var hangs: Bool {
        if case .menuItem = self { true } else { false }
    }
}
