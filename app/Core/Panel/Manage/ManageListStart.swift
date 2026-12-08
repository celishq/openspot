import Foundation

public enum ManageListStart: Equatable, Sendable {
    case top
    case offset(CGFloat)
    case row(String)
}
