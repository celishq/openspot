import Foundation

public enum LibraryDock: Equatable, Sendable {
    case away
    case movingIn
    case inLibrary
    case faded
    case movingOut

    public var isHeadingHome: Bool {
        self == .away || self == .movingOut
    }

    public var isMoving: Bool {
        self == .movingIn || self == .movingOut
    }

    public var showsPanel: Bool {
        self != .inLibrary && self != .faded
    }

    public var showsCopy: Bool {
        self == .inLibrary
    }

    public var fades: Bool {
        self == .faded || self == .away
    }

    var isInLibrary: Bool {
        self == .inLibrary || self == .faded
    }

    func leaving(isPaneShown: Bool) -> LibraryDock {
        self == .movingIn || self == .inLibrary && isPaneShown ? .movingOut : .away
    }
}
