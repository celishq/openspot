import Foundation

public enum NumberLook: Equatable, Sendable {
    case stat
    case ring
    case bar
    case list
    case series

    init?(variant: String) {
        switch variant {
        case "ring": self = .ring
        case "bar": self = .bar
        case "list": self = .list
        case "series": self = .series
        default: return nil
        }
    }

    init(block: TextBlock) {
        self = block.value(BlockKind.variantKey).flatMap(Self.init(variant:)) ?? .stat
    }
}
