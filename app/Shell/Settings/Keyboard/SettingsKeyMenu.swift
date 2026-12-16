import AppKit
import OpenspotCore

@MainActor
final class SettingsKeyMenu: NSObject {
    private let rows: [SettingRow]
    private var picked: SettingRow?

    private init(_ rows: [SettingRow]) {
        self.rows = rows
    }

    static func pick(of rows: [SettingRow], for label: String) -> SettingRow? {
        let choice = SettingsKeyMenu(rows)
        choice.menu(label).popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
        return choice.picked
    }

    private func menu(_ label: String) -> NSMenu {
        let menu = NSMenu()
        menu.addItem(.sectionHeader(title: "Use \(label) for"))
        var spots: [String] = []
        for row in rows where !spots.contains(row.spot) { spots.append(row.spot) }
        for spot in spots {
            let indices = rows.indices.filter { rows[$0].spot == spot }
            if indices.count == 1 {
                menu.addItem(item(indices[0], title: "\(rows[indices[0]].name) · \(rows[indices[0]].title)"))
            } else {
                let parent = NSMenuItem(title: rows[indices[0]].name, action: nil, keyEquivalent: "")
                let actions = NSMenu()
                for index in indices { actions.addItem(item(index, title: rows[index].title)) }
                parent.submenu = actions
                menu.addItem(parent)
            }
        }
        return menu
    }

    private func item(_ index: Int, title: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: #selector(choose), keyEquivalent: "")
        item.target = self
        item.tag = index
        return item
    }

    @objc private func choose(_ item: NSMenuItem) {
        picked = rows[item.tag]
    }
}
