import Foundation

public enum NumberLook: Equatable, Sendable {
    case stat
    case ring
    case bar
    case list

    init?(type: String) {
        switch type {
        case "ring": self = .ring
        case "bar": self = .bar
        case "list": self = .list
        default: return nil
        }
    }
}
