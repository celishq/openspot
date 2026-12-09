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
        window.contentMaxSize = NSSize(width: SpotTokens.libraryWindowMaxWidth, height: .greatestFiniteMagnitude)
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
            let editing = (firstResponder as? NSText).map { $0.delegate is NSSearchField ? ManageEditing.search : .text } ?? .none
            if let turn = model.takeSearchKey(key, editing: editing) {
                guard turn == .focus, let field = searchField(in: contentView?.superview) else { return true }
                makeFirstResponder(field)
                field.currentEditor()?.moveToEndOfDocument(nil)
                return false
            }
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

    private func searchField(in view: NSView?) -> NSSearchField? {
        guard let view else { return nil }
        if let field = view as? NSSearchField { return field }
        return view.subviews.lazy.compactMap { self.searchField(in: $0) }.first
    }

    static func click(_ event: NSEvent?, origin: CGPoint) -> CGPoint? {
        guard let event, event.type == .leftMouseUp || event.type == .leftMouseDown, let window = event.window as? SpotSheetWindow else { return nil }
        return window.panelPoint(of: event, origin: origin)
    }

    private func panelPoint(of event: NSEvent, origin: CGPoint) -> CGPoint {
        CGPoint(x: event.locationInWindow.x - origin.x, y: (contentView?.bounds.height ?? 0) - event.locationInWindow.y - origin.y)
    }
}
