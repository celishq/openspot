import AppKit
import OpenspotCore

final class DesktopMenu: NSMenu {
    @MainActor init(model: SpotsModel, card id: String) {
        super.init(title: "")
        autoenablesItems = false
        for (index, group) in model.desktopMenu(of: id).enumerated() {
            if index > 0 { addItem(.separator()) }
            for row in group { addItem(Self.item(of: row) { model.pressDesktopMenu($0, of: id) }) }
        }
    }

    required init(coder: NSCoder) {
        fatalError("A desktop menu comes from a card.")
    }

    @MainActor private static func item(of row: ActionMenu.Row, press: @escaping @MainActor (ActionMenu.Row) -> Void) -> NSMenuItem {
        let item = DesktopMenuItem(title: row.title) { press(row) }
        guard !row.children.isEmpty else { return item }
        let more = NSMenu()
        more.autoenablesItems = false
        for child in row.children { more.addItem(DesktopMenuItem(title: child.title) { press(child) }) }
        item.submenu = more
        return item
    }
}
