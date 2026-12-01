import Foundation

public enum SpotPlace: String, CaseIterable, Sendable {
    case grid
    case search
    case searchField = "attachment"
    case menuBar = "menubar"
    case window

    public static let authored: Set<SpotPlace> = [.grid, .search, .menuBar, .window]
    public static let chosen: [SpotPlace] = [.searchField, .menuBar, .window]

    public var key: String {
        rawValue
    }

    public var name: String {
        switch self {
        case .grid: "Grid"
        case .search: "Search"
        case .searchField: "Search Field"
        case .menuBar: "Menu Bar"
        case .window: "Window"
        }
    }

    var title: String {
        switch self {
        case .grid: "Show on the grid"
        case .search: "Show in the search"
        case .searchField: "Show beside the search field"
        case .menuBar: "Show in the menu bar"
        case .window: "Open in a window"
        }
    }

    var icon: String {
        switch self {
        case .grid: "square.grid.2x2"
        case .search: "magnifyingglass"
        case .searchField: "paperclip"
        case .menuBar: "menubar.rectangle"
        case .window: "macwindow"
        }
    }

    public var info: String? {
        switch self {
        case .searchField: "When the panel opens, what this spot reads shows on the right of the search field. Press Tab to hand it to a spot."
        case .grid, .search, .menuBar, .window: nil
        }
    }
}
