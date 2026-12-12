import Foundation

public enum HubDock: Equatable, Sendable {
    case away
    case movingIn
    case landed
    case inHub
    case movingOut

    public var isMoving: Bool {
        self == .movingIn || self == .movingOut
    }

    public var showsCopy: Bool {
        self == .inHub
    }

    func leaving(isPaneShown: Bool) -> HubDock {
        switch self {
        case .landed, .inHub: isPaneShown ? .movingOut : .away
        default: .away
        }
    }
}
