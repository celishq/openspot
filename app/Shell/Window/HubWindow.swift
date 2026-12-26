import AppKit
import OpenspotCore
import SwiftUI

final class HubWindow: AppWindow {
    private let model: SpotsModel
    private var tap = ModifierTap()
    private var heldKey: NSEvent?

    private var book: SettingsBook {
        model.settingsBook
    }

    override var closesOnEscape: Bool {
        false
    }

    init(model: SpotsModel, remembers: Bool = true, content: some View) {
        self.model = model
        super.init(title: "Hub", name: "hub-window", size: SpotTokens.hubWindowSize, minSize: SpotTokens.hubWindowMinSize, remembers: remembers, content: content)
        contentMaxSize = NSSize(width: HubColumns.windowWidths.upperBound, height: .greatestFiniteMagnitude)
        keepPlace()
    }

    static func click(_ event: NSEvent?, origin: CGPoint) -> CGPoint? {
        guard let event, event.type == .leftMouseUp || event.type == .leftMouseDown, let window = event.window as? HubWindow else { return nil }
        return window.panelPoint(of: event, origin: origin)
    }

    func keepPlace() {
        model.keepHub(window: contentRect(forFrameRect: frame))
    }

    override func makeKeyAndOrderFront(_ sender: Any?) {
        let isOpening = !isVisible
        super.makeKeyAndOrderFront(sender)
        if isOpening { makeFirstResponder(nil) }
    }

    override func makeFirstResponder(_ responder: NSResponder?) -> Bool {
        guard super.makeFirstResponder(responder) else { return false }
        guard let key = heldKey, let editor = (responder as? NSSearchField)?.currentEditor() else { return true }
        heldKey = nil
        editor.moveToEndOfDocument(nil)
        editor.keyDown(with: key)
        return true
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        record(event) || super.performKeyEquivalent(with: event)
    }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .flagsChanged { book.keyboard.hold(event.pressedModifiers) }
        if record(event) || take(event) { return }
        if isEscape(event), book.recording == nil { return }
        if event.type == .leftMouseDown { endTyping(outside: event.locationInWindow) }
        super.sendEvent(event)
    }

    private func endTyping(outside point: NSPoint) {
        guard let field = (firstResponder as? NSText)?.delegate as? NSTextField, !(field is NSSearchField) else { return }
        if !field.bounds.contains(field.convert(point, from: nil)) { makeFirstResponder(nil) }
    }

    private func record(_ event: NSEvent) -> Bool {
        guard book.recording != nil else { return false }
        if event.type == .flagsChanged {
            guard let modifier = tap.take(event.keyModifiers, at: event.timestamp) else { return false }
            return book.recordTap(modifier)
        }
        guard event.type == .keyDown else { return false }
        tap.spoil()
        let modifiers = event.keyModifiers
        let name = Shortcut(code: UInt32(event.keyCode), modifiers: modifiers)?.name ?? event.actionKey?.name ?? ""
        return book.record(key: name, modifiers: Shortcut.Modifiers.all.filter { modifiers.contains($0) }.compactMap(\.word))
    }

    private func take(_ event: NSEvent) -> Bool {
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
            return model.handleKey(key, editing: editing)
        case .leftMouseDown:
            heldKey = nil
        case .rightMouseDown:
            model.openRowMenu(at: panelPoint(of: event, origin: model.hub.pane.panelOrigin))
            return model.menu != nil
        default:
            break
        }
        return false
    }

    private func panelPoint(of event: NSEvent, origin: CGPoint) -> CGPoint {
        CGPoint(x: event.locationInWindow.x - origin.x, y: (contentView?.bounds.height ?? 0) - event.locationInWindow.y - origin.y)
    }

    override func endContent() {
        book.closed()
    }

    @objc func windowWillReturnUndoManager(_ window: NSWindow) -> UndoManager? {
        book.undo
    }

    @objc func windowDidBecomeKey(_ notification: Notification) {
        book.refresh(.outside)
    }

    @objc func windowDidResignKey(_ notification: Notification) {
        book.keyboard.hold(PressedModifiers())
    }

    @objc func windowDidResize(_ notification: Notification) {
        keepPlace()
    }

    @objc func windowDidMove(_ notification: Notification) {
        keepPlace()
    }

    @objc func windowShouldClose(_ sender: NSWindow) -> Bool {
        guard model.isHubOpen else { return true }
        model.closeHub()
        return false
    }
}
