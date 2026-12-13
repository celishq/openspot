import Foundation

public enum PlacePreview: Equatable, Sendable {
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
        case .panel: return nil
        }
    }

    public var isInPane: Bool {
        switch self {
        case .menuBarIcon, .floatOutline: false
        case .search, .searchItems, .field, .contextMenu: true
        }
    }
}
