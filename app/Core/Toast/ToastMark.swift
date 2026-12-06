import Foundation

public enum ToastMark: Equatable, Sendable {
    case icon(Icon)
    case work
    case symbol(String)

    static let undo = "trash"

    init(of note: ToastNote, from spot: Spot?) {
        if note.fix == .undo {
            self = spot.map { .icon($0.icon ?? .symbol($0.symbol)) } ?? .symbol(Self.undo)
        } else if case .message(_, let icon?) = note.face {
            self = .icon(spot.map { icon.placed(beside: $0.url) } ?? icon)
        } else if let symbol = note.kind.symbol {
            self = note.kind == .confirm ? spot.map { .icon($0.icon ?? .symbol($0.symbol)) } ?? .symbol(symbol) : .symbol(symbol)
        } else {
            self = .work
        }
    }
}
