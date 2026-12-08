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

    public var words: String {
        switch self {
        case .add(let name): "Added \(name) to the panel."
        case .remove(let name): "Removed \(name) from the panel."
        case .move(let name): "Moved \(name)."
        case .resize(let name): "Resized \(name)."
        case .pack: "Packed the panel."
        case .columns(let count): "The panel has \(count) columns."
        }
    }
}
