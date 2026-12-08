import AppKit
import OpenspotCore

extension SpotSheetWindow {
    static func make(library model: SpotsModel) -> SpotSheetWindow {
        let window = make(
            remembers: true,
            title: "Library",
            name: "library-window",
            size: SpotTokens.libraryWindowSize,
            minSize: SpotTokens.libraryWindowMinSize,
            content: LibraryView(model: model)
        )
        window.isMovableByWindowBackground = false
        window.book = model.settingsBook
        window.takesEscape = { true }
        window.takesEvent = { [weak window, weak model] event in
            guard let window, let model else { return false }
            return window.take(event, in: model)
        }
        return window
    }

    var libraryPanelFrame: NSRect {
        let content = contentRect(forFrameRect: frame)
        let origin = SpotTokens.libraryPanelOrigin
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
            model.openRowMenu(at: panelPoint(of: event))
            return model.menu != nil
        default:
            break
        }
        return false
    }

    private func panelPoint(of event: NSEvent) -> CGPoint {
        let origin = SpotTokens.libraryPanelOrigin
        return CGPoint(x: event.locationInWindow.x - origin.x, y: (contentView?.bounds.height ?? 0) - event.locationInWindow.y - origin.y)
    }
}
