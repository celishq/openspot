import Foundation

public enum NumberLook: Equatable, Sendable {
    case stat
    case ring
    case bar
    case list

    static let series = "series"

    init?(variant: String) {
        switch variant {
        case "ring": self = .ring
        case "bar": self = .bar
        case "list": self = .list
        case Self.series: self = .stat
        default: return nil
        }
    }
}
