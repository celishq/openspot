import Foundation

public struct TakenKey: Equatable, Sendable {
    public let trigger: Trigger
    public let use: String
    let item: String?
    let title: String

    public init(shortcut: Shortcut, use: String) {
        trigger = .key(shortcut)
        self.use = use
        item = nil
        title = use
    }

    init?(_ row: SettingRow) {
        guard row.kind == .key, let trigger = Trigger(text: row.value ?? "") else { return nil }
        self.trigger = trigger
        item = row.item
        title = row.title
        use = switch GlobalKey.Act(setting: row.key) {
        case .open: "opens \(row.name)"
        case .float: "floats \(row.name)"
        case .command: "runs \(row.name) · \(row.title)"
        case nil: row.key == AppSetting.fixKey.rawValue ? "opens a fix" : "opens \(AppSetting.name)"
        }
    }

    var modifiers: Shortcut.Modifiers? {
        if case .key(let shortcut) = trigger { shortcut.modifiers } else { nil }
    }
}
