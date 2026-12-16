import Foundation

public struct TakenKey: Equatable, Sendable {
    public let trigger: Trigger
    public let use: String
    let row: SettingRow?
    let title: String

    public init(shortcut: Shortcut, use: String) {
        trigger = .key(shortcut)
        self.use = use
        row = nil
        title = use
    }

    init?(_ row: SettingRow) {
        guard row.kind == .key, let trigger = Trigger(text: row.value ?? "") else { return nil }
        self.trigger = trigger
        self.row = row
        title = row.title
        use = switch GlobalKey.Act(setting: row.key) {
        case .open: "opens \(row.name)"
        case .float: "floats \(row.name)"
        case .command: "runs \(row.name) · \(row.title)"
        case nil where row.isPanelShortcut: "opens \(row.name) in the panel"
        case nil: row.key == AppSetting.fixKey.rawValue ? "opens a fix" : "opens \(AppSetting.name)"
        }
    }

    var item: String? {
        row?.item
    }

    var name: String {
        guard let row else { return use }
        return row.isOfApp ? row.title : "\(row.name) · \(row.title)"
    }
}
