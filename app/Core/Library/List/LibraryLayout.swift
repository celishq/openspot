import Foundation

public enum LibraryLayout: String, CaseIterable, Sendable {
    case icon
    case list

    public var title: String {
        switch self {
        case .icon: "Grid"
        case .list: "List"
        }
    }

    public var symbol: String {
        switch self {
        case .icon: "square.grid.2x2"
        case .list: "list.bullet"
        }
    }
}
