import Foundation

public enum SpotPlace: String, CaseIterable, Sendable {
    case panel = "panel"
    case desktop
    case search
    case searchItems = "search-items"
    case attachment
    case menu
    case menuBar = "menubar"
    case float

    public enum Source: Sendable {
        case manifest
        case card
        case uses
        case items
        case offers
        case sheet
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
        case .desktop: .card
        case .searchItems: .items
        case .attachment: .uses
        case .menu: .offers
        case .float: .sheet
        }
    }

    public var control: Control {
        self == .float ? .key : .toggle
    }

    var isToggle: Bool {
        hasTile && control == .toggle
    }

    var isOnByDefault: Bool {
        [.search, .searchItems, .attachment, .menu].contains(self)
    }

    var onlyHides: Bool {
        [.attachment, .menu].contains(self)
    }

    var isInSearch: Bool {
        [.search, .searchItems, .attachment].contains(self)
    }

    public var hasTile: Bool {
        self != .panel
    }

    public var key: String {
        self == .desktop ? "\(ReservedWord.prefix).\(rawValue)" : rawValue
    }

    public var word: String {
        self == .panel ? "card" : rawValue
    }

    init?(key: String) {
        guard let place = Self.allCases.first(where: { $0.key == key }) else { return nil }
        self = place
    }

    public init?(word: String) {
        guard let place = Self.allCases.first(where: { $0.word == word }) else { return nil }
        self = place
    }

    public var name: String {
        switch self {
        case .panel: "Panel"
        case .desktop: "Desktop"
        case .search: "Find by name"
        case .searchItems: "Find its items"
        case .attachment: "Offer in the search field"
        case .menu: "Context Menu"
        case .menuBar: "Menu Bar"
        case .float: "Open at the pointer"
        }
    }

    var title: String {
        switch self {
        case .panel: "Show on the panel"
        case .desktop: "Show on the desktop"
        case .search: "Show in the search"
        case .searchItems: "Show its items in the search"
        case .attachment: "Show beside the search field"
        case .menu: "Show in context menus"
        case .menuBar: "Show in the menu bar"
        case .float: "Float at the pointer"
        }
    }

    var change: String {
        switch self {
        case .panel: "the panel"
        case .desktop: "the desktop"
        case .search, .searchItems: "the search"
        case .attachment: "the search field"
        case .menu: "context menus"
        case .menuBar: "the menu bar"
        case .float: "how a spot opens"
        }
    }

    var icon: String {
        switch self {
        case .panel: "square.grid.2x2"
        case .desktop: "menubar.dock.rectangle"
        case .search: "magnifyingglass"
        case .searchItems: "list.bullet"
        case .attachment: "paperclip"
        case .menu: "contextualmenu.and.cursorarrow"
        case .menuBar: "menubar.rectangle"
        case .float: "rectangle.on.rectangle"
        }
    }

    public var info: String? {
        switch self {
        case .desktop: "The card sits on your desktop, behind your windows. To see it, show the desktop."
        case .searchItems: "Search lists what the spot holds, such as each saved link. You still find the spot by its name."
        case .attachment: "When you open the panel, what this spot reads appears in the search field. Press Tab to pass it to a spot."
        case .menu: "Press ⌘K on a link, a text or a file, and the spot’s actions show in its menu."
        case .search: "Type the name of the spot in the search to open it."
        case .float: "The spot opens in a small window at the pointer."
        case .panel, .menuBar: nil
        }
    }
}
