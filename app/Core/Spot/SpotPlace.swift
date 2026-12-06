import Foundation

public enum SpotPlace: String, CaseIterable, Sendable {
    case panel = "panel"
    case search
    case searchItems = "search-items"
    case attachment
    case menu
    case menuBar = "menubar"
    case window
    case float

    public enum Source: Sendable {
        case manifest
        case uses
        case items
        case offers
        case sheet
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
        case .panel, .search, .menuBar: .manifest
        case .window: .sheet
        case .searchItems: .items
        case .attachment: .uses
        case .menu: .offers
        case .float: .window
        }
    }

    public var control: Control {
        self == .float ? .key : .toggle
    }

    public var hasTile: Bool {
        self != .panel
    }

    public var key: String {
        rawValue
    }

    public var word: String {
        self == .panel ? "card" : rawValue
    }

    public init?(word: String) {
        guard let place = Self.allCases.first(where: { $0.word == word }) else { return nil }
        self = place
    }

    public var name: String {
        switch self {
        case .panel: "Panel"
        case .search: "Spot in Search"
        case .searchItems: "Items in Search"
        case .attachment: "Search Field"
        case .menu: "Context Menu"
        case .menuBar: "Menu Bar"
        case .window: "Window"
        case .float: "Float"
        }
    }

    var title: String {
        switch self {
        case .panel: "Show on the panel"
        case .search: "Show in the search"
        case .searchItems: "Show its items in the search"
        case .attachment: "Show beside the search field"
        case .menu: "Show in context menus"
        case .menuBar: "Show in the menu bar"
        case .window: "Open in a window"
        case .float: "Float at the pointer"
        }
    }

    var change: String {
        switch self {
        case .panel: "the panel"
        case .search, .searchItems: "the search"
        case .attachment: "the search field"
        case .menu: "context menus"
        case .menuBar: "the menu bar"
        case .window, .float: "how a spot opens"
        }
    }

    var icon: String {
        switch self {
        case .panel: "square.grid.2x2"
        case .search: "magnifyingglass"
        case .searchItems: "list.bullet"
        case .attachment: "paperclip"
        case .menu: "contextualmenu.and.cursorarrow"
        case .menuBar: "menubar.rectangle"
        case .window: "macwindow"
        case .float: "rectangle.on.rectangle"
        }
    }

    public var info: String? {
        switch self {
        case .searchItems: "Search lists what the spot holds, such as each saved link. You still find the spot by its name."
        case .attachment: "When the panel opens, what this spot reads shows on the right of the search field. Press Tab to hand it to a spot."
        case .menu: "Press ⌘K on a link, a text or a file, and the spot’s actions show in its menu."
        case .panel, .search, .menuBar, .window, .float: nil
        }
    }
}
