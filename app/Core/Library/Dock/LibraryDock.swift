import Foundation

public enum LibraryDock: Equatable, Sendable {
    case away
    case movingIn
    case landed
    case inLibrary
    case movingOut

    public var isMoving: Bool {
        self == .movingIn || self == .movingOut
    }

    public var showsCopy: Bool {
        self == .inLibrary
    }

    func leaving(isPaneShown: Bool) -> LibraryDock {
        switch self {
        case .landed, .inLibrary: isPaneShown ? .movingOut : .away
        default: .away
        }
    }
}
