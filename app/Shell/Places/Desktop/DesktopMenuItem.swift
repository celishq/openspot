import AppKit

final class DesktopMenuItem: NSMenuItem {
    private let act: @MainActor () -> Void

    @MainActor init(title: String, act: @escaping @MainActor () -> Void) {
        self.act = act
        super.init(title: title, action: #selector(press), keyEquivalent: "")
        target = self
    }

    required init(coder: NSCoder) {
        fatalError("A desktop menu item comes from an action.")
    }

    @MainActor @objc private func press() {
        act()
    }
}
