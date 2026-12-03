import AppKit
import OpenspotCore
import SwiftUI

@MainActor
final class OpenspotItem {
    private static let name = Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "Openspot"

    private let item = NSStatusBar.system.statusItem(withLength: SpotTokens.menuBarPill.width)
    private var icon: MenuBarHost<OpenspotItemView>?
    private var drag: SpotMenuBarDrag?

    init(model: SpotsModel, target: AnyObject, action: Selector, onDragEnter: @escaping () -> Void, onDrop: @escaping ([URL]) -> Void) {
        #if DEBUG
        let image = NSImage(named: "MenuBarIconNightly")
        #else
        let image = NSImage(named: "MenuBarIcon")
        #endif
        item.length -= padding
        item.button?.setAccessibilityLabel(Self.name)
        item.button?.target = target
        item.button?.action = action
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        drag = item.button.map { SpotMenuBarDrag(button: $0, onEnter: onDragEnter, onDrop: onDrop) }
        icon = image.flatMap { makeIcon(model: model, image: $0) }
    }

    var frame: NSRect? {
        item.button?.window.flatMap { $0.occlusionState.contains(.visible) ? $0.frame : nil }
    }

    func contains(_ point: NSPoint) -> Bool {
        item.button?.window?.frame.contains(point) == true
    }

    private var padding: CGFloat {
        item.button?.window.map { $0.frame.width - item.length } ?? 0
    }

    static func asksMenu(_ event: NSEvent) -> Bool {
        event.type == .rightMouseUp || event.modifierFlags.contains(.control)
    }

    func openMenu(target: AnyObject, show: Selector) {
        let menu = NSMenu()
        menu.addItem(withTitle: "Show \(Self.name)", action: show, keyEquivalent: "").target = target
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit \(Self.name)", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        item.menu = menu
        item.button?.performClick(nil)
        item.menu = nil
    }

    func show(running summary: String?) {
        item.button?.toolTip = summary
        item.button?.setAccessibilityLabel(summary ?? Self.name)
    }

    private func makeIcon(model: SpotsModel, image: NSImage) -> MenuBarHost<OpenspotItemView>? {
        guard let button = item.button else { return nil }
        let host = MenuBarHost(rootView: OpenspotItemView(model: model, image: image))
        let height = max(button.bounds.height, SpotTokens.menuBarPill.height)
        let width = SpotTokens.menuBarPill.width
        host.frame = NSRect(x: (button.bounds.width - width) / 2, y: (button.bounds.height - height) / 2, width: width, height: height)
        host.autoresizingMask = [.width, .height]
        button.addSubview(host)
        return host
    }
}
