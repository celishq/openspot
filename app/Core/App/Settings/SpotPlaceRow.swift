import Foundation

public enum SpotPlaceRow: Identifiable, Equatable, Sendable {
    case panel
    case place(SpotPlace, toggle: SettingRow)

    public var place: SpotPlace {
        switch self {
        case .panel: .panel
        case .place(let place, _): place
        }
    }

    public var toggle: SettingRow? {
        if case .place(_, let toggle) = self { toggle } else { nil }
    }

    public var title: String {
        place.name
    }

    public var id: String {
        place.key
    }
}
