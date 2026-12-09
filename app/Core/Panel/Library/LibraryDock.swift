import Foundation

public enum LibraryDock: Equatable, Sendable {
    case away
    case movingIn
    case inLibrary
    case movingOut

    public var isAtRest: Bool {
        self == .away || self == .movingOut
    }

    public var isMoving: Bool {
        self == .movingIn || self == .movingOut
    }

    public var showsPanel: Bool {
        self != .inLibrary
    }

    public var showsCopy: Bool {
        self == .inLibrary
    }

    func leaving(isPaneShown: Bool) -> LibraryDock {
        self == .movingIn || self == .inLibrary && isPaneShown ? .movingOut : .away
    }
}
