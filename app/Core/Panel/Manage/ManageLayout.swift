import Foundation

public enum ManageLayout: String, CaseIterable, Sendable {
    case list
    case grid

    public var title: String {
        switch self {
        case .list: "List"
        case .grid: "Grid"
        }
    }

    public var symbol: String {
        switch self {
        case .list: "list.bullet"
        case .grid: "square.grid.2x2"
        }
    }
}
