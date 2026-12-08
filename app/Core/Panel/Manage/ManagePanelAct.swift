import Foundation

public enum ManagePanelAct: Equatable, Sendable {
    case add
    case remove

    public var title: String {
        switch self {
        case .add: "Add to Panel"
        case .remove: "Remove from Panel"
        }
    }

    public var symbol: String {
        switch self {
        case .add: "rectangle.badge.plus"
        case .remove: "rectangle.badge.minus"
        }
    }
}
