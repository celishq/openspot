import Foundation

public enum SpotOpenRow: Identifiable, Equatable, Sendable {
    case panel(key: SettingRow?)
    case place(SpotPlace, toggle: SettingRow)
    case float(key: SettingRow)
    case command(key: SettingRow)

    public var place: SpotPlace? {
        switch self {
        case .panel: .panel
        case .place(let place, _): place
        case .float: .float
        case .command: nil
        }
    }

    public var key: SettingRow? {
        switch self {
        case .panel(let key): key
        case .float(let key), .command(let key): key
        case .place: nil
        }
    }

    public var toggle: SettingRow? {
        if case .place(_, let toggle) = self { toggle } else { nil }
    }

    public var title: String {
        place?.name ?? key?.title ?? ""
    }

    public var id: String {
        place?.key ?? key?.item ?? title
    }
}
