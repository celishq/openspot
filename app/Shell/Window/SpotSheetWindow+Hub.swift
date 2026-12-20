import AppKit
import OpenspotCore
import SwiftUI

extension SpotSheetWindow {
    static func make(hub model: SpotsModel, remembers: Bool = true, content: some View) -> SpotSheetWindow {
        let window = make(
            remembers: remembers,
            title: "Hub",
            name: "hub-window",
            size: SpotTokens.hubWindowSize,
            minSize: SpotTokens.hubWindowMinSize,
            bridges: true,
            content: content
        )
        window.contentMaxSize = NSSize(width: HubColumns.windowWidths.upperBound, height: .greatestFiniteMagnitude)
        window.book = model.settingsBook
        window.moved = { [weak window, weak model] in
            guard let window else { return }
            model?.keepHub(window: window.contentRect(forFrameRect: window.frame))
        }
        window.moved()
        window.takesEscape = { true }
        window.takesEvent = { [weak window, weak model] event in
            guard let window, let model else { return false }
            return window.take(event, in: model)
        }
        return window
    }

    private func take(_ event: NSEvent, in model: SpotsModel) -> Bool {
        if [.leftMouseDown, .rightMouseDown, .otherMouseDown].contains(event.type) { model.returnToHub() }
        switch event.type {
        case .flagsChanged:
            model.hold(event.keyModifiers)
        case .keyUp:
            model.releaseKey()
        case .keyDown:
            heldKey = nil
            guard let key = event.actionKey, !textKeeps(key) else { return false }
            let editing = (firstResponder as? NSText).map { $0.delegate is NSSearchField ? HubEditing.search : .text } ?? .none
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
            model.openRowMenu(at: panelPoint(of: event, origin: model.hub.panelOrigin))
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
