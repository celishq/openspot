import Foundation

public enum LibraryDock: Equatable, Sendable {
    case away
    case movingIn
    case inLibrary
    case movingOut

    public var isHeadingHome: Bool {
        self == .away || self == .movingOut
    }

    public var isMoving: Bool {
        self == .movingIn || self == .movingOut
    }

    public var showsCopy: Bool {
        self == .inLibrary
    }

    func leaving(isPaneShown: Bool) -> LibraryDock {
        switch self {
        case .movingIn: .movingOut
        case .inLibrary: isPaneShown ? .movingOut : .away
        default: .away
        }
    }
}
