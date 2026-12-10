import Foundation

public enum PanelChange: Equatable, Sendable {
    case add(String)
    case remove(String)
    case move(String)
    case resize(String)
    case pack
    case columns(Int)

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
