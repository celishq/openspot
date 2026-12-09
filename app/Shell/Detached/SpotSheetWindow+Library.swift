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
        window.fitColumns()
        window.isOpaque = true
        window.backgroundColor = .windowBackgroundColor
        window.isMovableByWindowBackground = false
        window.book = model.settingsBook
        window.model = model
        window.keepLibrary()
        window.takesEscape = { true }
        window.takesEvent = { [weak window, weak model] event in
            guard let window, let model else { return false }
            return window.take(event, in: model)
        }
        return window
    }

    func fitColumns() {
        let widths = LibraryColumns.windowWidths
        contentMinSize = NSSize(width: widths.lowerBound, height: SpotTokens.libraryWindowMinSize.height)
        contentMaxSize = NSSize(width: widths.upperBound, height: .greatestFiniteMagnitude)
        let content = contentRect(forFrameRect: frame)
        let width = LibraryColumns.fit(window: content.width, columns: SpotTokens.layout.columns)
        guard width != content.width else { return }
        setFrame(frameRect(forContentRect: NSRect(x: content.minX, y: content.minY, width: width, height: content.height)), display: true)
    }

    private func take(_ event: NSEvent, in model: SpotsModel) -> Bool {
        switch event.type {
        case .flagsChanged:
            model.hold(event.keyModifiers)
        case .keyUp:
            model.releaseKey()
        case .keyDown:
            heldKey = nil
            guard let key = event.actionKey, !textKeeps(key) else { return false }
            let editing = (firstResponder as? NSText).map { $0.delegate is NSSearchField ? LibraryEditing.search : .text } ?? .none
            if let turn = model.takeSearchKey(key, editing: editing) {
                if turn == .focus { heldKey = event }
                return true
            }
            if model.handleKey(key, editing: editing) { return true }
            guard key == ActionKey(name: "w", isCommand: true) else { return false }
            performClose(nil)
            return true
        case .leftMouseDown:
            heldKey = nil
        case .rightMouseDown:
            model.openRowMenu(at: panelPoint(of: event, origin: model.library.panelOrigin))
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
