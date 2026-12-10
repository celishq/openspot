import Foundation

public enum LibraryListStart: Equatable, Sendable {
    case top
    case offset(CGFloat)
    case row(String)
}
