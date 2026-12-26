import Foundation

public enum PanePreview: Equatable, Sendable {
    case place(spot: String, SpotPlace)
    case alias(spot: String, word: String?)
    case menu(Thing.ContentType)
    case look(ListedTheme)

    public init?(of item: HubListItem?, pointed row: PointedPlace.Row?, alias word: String?, takesAlias: Bool = true, demo type: Thing.ContentType, look: ListedTheme?) {
        guard let item else { return nil }
        switch item.kind {
        case .page(.look):
            guard let look else { return nil }
            self = .look(look)
        case .page(.contextMenu):
            self = .menu(type)
        case .own:
            if row == .alias, takesAlias {
                self = .alias(spot: item.id, word: word)
                return
            }
            let place: SpotPlace? = if case .place(let place)? = row { place } else if case .search? = item.place { .search } else { nil }
            guard let shown = place, shown.hasPreview else { return nil }
            self = .place(spot: item.id, shown)
        default:
            return nil
        }
    }

    public var isInPane: Bool {
        switch self {
        case .place(_, let place): place.isPreviewInPane
        case .alias, .menu, .look: true
        }
    }
}
