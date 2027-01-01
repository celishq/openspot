import AppKit
import OpenspotCore
import SwiftUI

final class FloatPanel: NSPanel, FloatFrame {
    private var model: SpotsModel?
    private var id = ""
    var anchor: FloatAnchor?

    override var canBecomeKey: Bool { true }

    override func resignKey() {
        super.resignKey()
        switch anchor {
        case .caret: break
        case .menuItem(let item) where !item.contains(NSEvent.mouseLocation): break
        default: return
        }
        guard isVisible, model?.menuHome != .float(id) else { return }
        model?.land(id)
    }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, let model, let key = event.actionKey, !textKeeps(key), model.handleFloatKey(key, in: id) { return }
        if event.type == .rightMouseDown, model?.opensMenu(inFloat: id) == true { return }
        super.sendEvent(event)
    }

    func show(at pointer: NSPoint, isDragging: Bool) {
        move(to: anchor ?? .pointer(pointer))
        if isDragging {
            orderFrontRegardless()
        } else {
            NSApp.activate(ignoringOtherApps: true)
            makeKeyAndOrderFront(nil)
        }
    }

    func end() {
        orderOut(nil)
    }

    private func fit(_ size: CGSize) {
        grow(to: size)
        if let entry = model?.card(id: id) { take(SurfaceEdge(float: entry.kind, size: entry.size)) }
    }

    static func make(model: SpotsModel, id: String, as kind: FloatKind, at anchor: FloatAnchor?, onMenu: @escaping (CGRect?) -> Void) -> FloatPanel {
        let panel = FloatPanel(
            contentRect: NSRect(x: 0, y: 0, width: SpotTokens.panelWidth, height: SpotTokens.cell),
            styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        panel.model = model
        panel.id = id
        panel.anchor = anchor
        panel.isMovableByWindowBackground = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.take(clear: SpotFloatView(model: model, id: id, kind: kind, onMenu: onMenu) { [weak panel] in panel?.fit($0) }, hasShadow: true)
        return panel
    }
}
