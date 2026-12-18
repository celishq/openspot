import Foundation

public enum WindowChange: Equatable, Sendable {
    case opened(UInt32, WindowKind, app: String, isNew: Bool)
    case closed(UInt32, WindowKind, app: String)
}
