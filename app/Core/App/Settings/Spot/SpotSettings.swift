import Foundation

public struct SpotSettings: Equatable, Sendable {
    public enum Part: String, CaseIterable, Sendable {
        case own = "Settings"
        case notifications = "Notifications"
        case places = "Where It Shows"
        case search = "Search"
        case shortcuts = "Shortcuts"
        case hidden = "Hidden from Search"
        case permissions = "Permissions"

        public var title: String {
            rawValue
        }
    }

    public let use: SettingRow?
    public let own: [SettingGroup]
    public let notifications: [SettingRow]
    public let places: [SettingRow]
    public let search: [SettingRow]
    public let alias: SettingRow?
    public let shortcuts: [SettingRow]
    public let actions: [SettingRow]
    public let reach: [SettingRow]
    public let onlyReads: Bool

    init(_ rows: [SettingRow] = []) {
        let keys = rows.filter { $0.group == .shortcut }
        use = rows.first { $0.group == .use }
        own = Self.groups(of: rows.filter { $0.group == .own })
        notifications = rows.filter { $0.group == .notifications }
        places = rows.filter { $0.place?.isOfSearch == false }
        search = rows.filter { $0.place?.isOfSearch == true }
        alias = rows.first { $0.group == .alias }
        shortcuts = keys.filter { $0.act == .open } + keys.filter { $0.act == .float } + keys.filter { $0.act != .open && $0.act != .float }
        actions = rows.filter { $0.group == .action }
        reach = rows.filter { $0.group == .reach }
        let picks = rows.filter { $0.group == .own && ($0.kind == .files || $0.kind == .file) }
        onlyReads = reach.isEmpty && !picks.isEmpty && picks.allSatisfy(\.isReadOnly)
    }

    private static func groups(of rows: [SettingRow]) -> [SettingGroup] {
        rows.reduce(into: []) { groups, row in
            if row.kind == .items {
                groups.append(SettingGroup(title: row.title, rows: [row]))
            } else if let last = groups.last, last.rows.last?.kind != .items {
                groups[groups.count - 1] = SettingGroup(title: last.title, rows: last.rows + [row])
            } else {
                groups.append(SettingGroup(title: Part.own.title, rows: [row]))
            }
        }
    }
}
