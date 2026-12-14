import Foundation

public enum PlacePreview: Hashable, Sendable {
    case panel
    case menuBarIcon
    case search
    case searchItems
    case field
    case contextMenu

    public init?(_ place: SpotPlace) {
        switch place {
        case .menuBar: self = .menuBarIcon
        case .float: return nil
        case .search: self = .search
        case .searchItems: self = .searchItems
        case .attachment: self = .field
        case .menu: self = .contextMenu
        case .panel: self = .panel
        }
    }

    public var isInPane: Bool {
        switch self {
        case .menuBarIcon: false
        case .panel, .search, .searchItems, .field, .contextMenu: true
        }
    }
}
