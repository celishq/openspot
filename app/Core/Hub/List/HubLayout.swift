import Foundation

public enum HubLayout: String, CaseIterable, Sendable {
    case list
    case grid = "icon"

    public var title: String {
        switch self {
        case .list: "List"
        case .grid: "Grid"
        }
    }

    public var symbol: String {
        switch self {
        case .list: "list.bullet"
        case .grid: "square.grid.3x2"
        }
    }
}
