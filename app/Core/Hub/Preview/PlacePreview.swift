import Foundation

public enum PlacePreview: Hashable, Sendable {
    case panel
    case menuBarIcon
    case floatOutline
    case search
    case searchItems
    case field
    case contextMenu

    public init?(_ place: SpotPlace) {
        switch place {
        case .menuBar: self = .menuBarIcon
        case .float: self = .floatOutline
        case .search: self = .search
        case .searchItems: self = .searchItems
        case .attachment: self = .field
        case .menu: self = .contextMenu
        case .panel: self = .panel
        }
    }

    public var isInPane: Bool {
        switch self {
        case .menuBarIcon, .floatOutline: false
        case .panel, .search, .searchItems, .field, .contextMenu: true
        }
    }
}
