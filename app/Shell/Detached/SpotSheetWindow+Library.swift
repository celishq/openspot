import AppKit
import OpenspotCore
import SwiftUI

extension SpotSheetWindow {
    static func make(library model: SpotsModel, remembers: Bool = true, content: some View) -> SpotSheetWindow {
        let window = make(
            remembers: remembers,
            title: "Library",
            name: "library-window",
            size: SpotTokens.libraryWindowSize,
            minSize: SpotTokens.libraryWindowMinSize,
            bridges: true,
            content: content
        )
        window.titleVisibility = .hidden
        window.isOpaque = true
        window.backgroundColor = .windowBackgroundColor
        window.isMovableByWindowBackground = false
        window.book = model.settingsBook
        window.takesEscape = { true }
        window.takesEvent = { [weak window, weak model] event in
            guard let window, let model else { return false }
            return window.take(event, in: model)
        }
        return window
    }

    func libraryPanelFrame(at origin: CGPoint) -> NSRect {
        let content = contentRect(forFrameRect: frame)
        return NSRect(x: content.minX + origin.x, y: content.maxY - origin.y - SpotTokens.windowHeight, width: SpotTokens.windowWidth, height: SpotTokens.windowHeight)
    }

    private func take(_ event: NSEvent, in model: SpotsModel) -> Bool {
        switch event.type {
        case .flagsChanged:
            model.hold(event.keyModifiers)
        case .keyUp:
            model.releaseKey()
        case .keyDown:
            guard let key = event.actionKey, !textKeeps(key) else { return false }
            if model.handleKey(key) { return true }
            guard key == ActionKey(name: "w", isCommand: true) else { return false }
            performClose(nil)
            return true
        case .rightMouseDown:
            model.openRowMenu(at: panelPoint(of: event, origin: model.manage.panelOrigin))
            return model.menu != nil
        default:
            break
        }
        return false
    }

    static func click(_ event: NSEvent?, origin: CGPoint) -> CGPoint? {
        guard let event, event.type == .leftMouseUp || event.type == .leftMouseDown, let window = event.window as? SpotSheetWindow else { return nil }
        return window.panelPoint(of: event, origin: origin)
    }

    private func panelPoint(of event: NSEvent, origin: CGPoint) -> CGPoint {
        CGPoint(x: event.locationInWindow.x - origin.x, y: (contentView?.bounds.height ?? 0) - event.locationInWindow.y - origin.y)
    }
}
