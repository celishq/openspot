import Foundation

public enum LibraryDock: Equatable, Sendable {
    case away
    case movingIn
    case docked
    case hidden
    case movingOut

    public var isOverPane: Bool {
        self == .movingIn || self == .docked
    }

    public var isInLibrary: Bool {
        self == .docked || self == .hidden
    }

    public var isAtRest: Bool {
        self == .away || self == .movingOut
    }

    public var isMoving: Bool {
        self == .movingIn || self == .movingOut
    }

    public var showsPanel: Bool {
        self != .hidden
    }
}
