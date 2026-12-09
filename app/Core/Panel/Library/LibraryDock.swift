import Foundation

public enum LibraryDock: Equatable, Sendable {
    case away
    case movingIn
    case docked
    case movingOut

    public var isOverPane: Bool {
        self == .movingIn || self == .docked
    }
}
