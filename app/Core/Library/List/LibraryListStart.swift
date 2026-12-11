import Foundation

public enum LibraryListStart: Equatable, Sendable {
    case top
    case offset(CGFloat)
    case row(String)

    init(kept offset: CGFloat) {
        self = offset > 0 ? .offset(offset) : .top
    }
}
