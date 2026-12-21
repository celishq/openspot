import Foundation

public struct SettingItems: Equatable, Sendable {
    static let removeKey = ActionKey(name: "backspace", isCommand: true)

    public let items: [SpotItem]
    public let new: CommandAction?
    public let remove: CommandAction?

    init(_ frame: Frame, of spot: Spot) {
        items = frame.items
        new = frame.newActionID.flatMap { id in frame.actions.first { $0.id == id } ?? spot.commands.first { $0.id == id }.map(CommandAction.command) }
        remove = frame.actions.first { $0.key == Self.removeKey && $0.scope == .item }
    }

    init(_ entries: [SettingsListEntry], of row: SettingRow, form: ItemForm?) {
        items = entries.map { SpotItem(title: $0.title, subtitle: $0.isDefault ? "Default" : $0.line, run: $0.text, isSelectable: !$0.isDefault) }
        new = form.map { CommandAction(id: "add", title: $0.title) }
        remove = CommandAction(id: "remove", title: "Remove from \(row.title)", key: Self.removeKey)
    }
}
