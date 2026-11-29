import Foundation

public enum ToastMark: Equatable, Sendable {
    case icon(Icon)
    case work
    case symbol(String)

    init(of note: ToastNote, from spot: Spot?) {
        if case .message(_, let icon?) = note.face {
            self = .icon(spot.map { SpotFile.placed(icon, beside: $0.url) } ?? icon)
        } else if let symbol = note.kind.symbol {
            self = note.kind == .confirm ? spot.map { .icon($0.icon ?? .symbol($0.symbol)) } ?? .symbol(symbol) : .symbol(symbol)
        } else {
            self = .work
        }
    }
}
