import AppKit
import OpenspotCore

final class DesktopMenu: NSMenu {
    @MainActor init(model: SpotsModel, card id: String, isInFront: Bool) {
        super.init(title: "")
        autoenablesItems = false
        for group in model.desktopMenu(of: id) {
            for row in group { addItem(Self.item(of: row) { model.pressDesktopMenu($0, of: id) }) }
            addItem(.separator())
        }
        addItem(DesktopMenuItem(title: isInFront ? "Move to Back" : "Move to Front") { model.bringDesktopCard(id, toFront: !isInFront) })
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
