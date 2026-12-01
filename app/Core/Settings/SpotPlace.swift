import Foundation

public enum SpotPlace: String, CaseIterable, Sendable {
    case grid
    case search
    case searchField = "attachment"
    case menuBar = "menubar"
    case window
    case float

    public enum Source: Sendable {
        case manifest
        case uses
        case window
    }

    public enum Control: Sendable {
        case toggle
        case key
    }

    public static let authored = Set(allCases.filter { $0.source == .manifest })
    public static let tiles = allCases.filter(\.hasTile)

    public var source: Source {
        switch self {
        case .grid, .search, .menuBar, .window: .manifest
        case .searchField: .uses
        case .float: .window
        }
    }

    public var control: Control {
        self == .float ? .key : .toggle
    }

    public var hasTile: Bool {
        self != .grid && self != .search
    }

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
        case .float: "Float"
        }
    }

    var title: String {
        switch self {
        case .grid: "Show on the grid"
        case .search: "Show in the search"
        case .searchField: "Show beside the search field"
        case .menuBar: "Show in the menu bar"
        case .window: "Open in a window"
        case .float: "Float at the pointer"
        }
    }

    var icon: String {
        switch self {
        case .grid: "square.grid.2x2"
        case .search: "magnifyingglass"
        case .searchField: "paperclip"
        case .menuBar: "menubar.rectangle"
        case .window: "macwindow"
        case .float: "rectangle.on.rectangle"
        }
    }

    public var info: String? {
        switch self {
        case .searchField: "When the panel opens, what this spot reads shows on the right of the search field. Press Tab to hand it to a spot."
        case .grid, .search, .menuBar, .window, .float: nil
        }
    }
}
