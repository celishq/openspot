import Foundation

public enum PanePreview: Equatable, Sendable {
    case place(spot: String, SpotPlace)
    case menu(Thing.ContentType)
    case look(ListedTheme)

    public init?(of item: HubListItem?, pointed place: SpotPlace?, demo type: Thing.ContentType, look: ListedTheme?) {
        guard let item else { return nil }
        switch item.kind {
        case .page(.look):
            guard let look else { return nil }
            self = .look(look)
        case .page(.contextMenu):
            self = .menu(type)
        case .spot:
            guard let shown = place ?? (item.isInSearch ? .search : nil), shown.hasPreview else { return nil }
            self = .place(spot: item.id, shown)
        default:
            return nil
        }
    }

    public var isInPane: Bool {
        switch self {
        case .place(_, let place): place.isPreviewInPane
        case .menu, .look: true
        }
    }
}
