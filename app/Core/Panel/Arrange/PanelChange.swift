import Foundation

public enum PanelChange: Equatable, Sendable {
    case add
    case remove
    case move
    case resize
    case pack
    case columns

    public var title: String {
        switch self {
        case .add: "Add to Panel"
        case .remove: "Remove from Panel"
        case .move: "Move"
        case .resize: "Resize"
        case .pack: "Pack"
        case .columns: "Columns"
        }
    }
}
