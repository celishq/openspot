import Foundation

extension SettingRow {
    public enum Group: Equatable, Sendable {
        case use
        case own
        case reach
        case notifications
        case place(SpotPlace)
        case alias
        case action
        case shortcut
        case titled(String?)
    }

    public var place: SpotPlace? {
        if case .place(let place) = group { place } else { nil }
    }

    public var act: GlobalKey.Act? {
        kind == .key ? GlobalKey.Act(setting: key) : nil
    }

    public var shortcutTitle: String {
        act == .open ? "Open \(name)" : title
    }
}
