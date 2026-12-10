import Foundation

public enum LibraryPanelAct: Equatable, Sendable {
    case add
    case remove

    public var title: String {
        switch self {
        case .add: "Add to Panel"
        case .remove: "Remove from Panel"
        }
    }
}
