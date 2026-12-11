import Foundation

public enum LibraryDock: Equatable, Sendable {
    case away
    case movingIn
    case inLibrary
    case leavingPane
    case faded
    case movingOut

    public var isHeadingHome: Bool {
        self == .away || self == .movingOut
    }

    public var isMoving: Bool {
        self == .movingIn || self == .movingOut
    }

    public var showsPanel: Bool {
        self != .faded
    }

    public var showsCopy: Bool {
        self == .inLibrary || self == .leavingPane
    }

    public var fades: Bool {
        self == .faded || self == .away
    }

    var isInLibrary: Bool {
        self == .inLibrary || self == .leavingPane || self == .faded
    }

    func leaving(isPaneShown: Bool) -> LibraryDock {
        switch self {
        case .movingIn: .movingOut
        case .inLibrary: isPaneShown ? .leavingPane : .away
        default: .away
        }
    }
}
