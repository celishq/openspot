import AppKit
import OpenspotCore
import SwiftUI

final class SpotFloatPanel: NSPanel, NSWindowDelegate {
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
        guard isVisible else { return }
        model?.land(id)
    }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, let model, let key = event.actionKey, !textKeeps(key), model.handleFloatKey(key, in: id) { return }
        super.sendEvent(event)
    }

    func show(at pointer: NSPoint, isDragging: Bool) {
        let place = ScreenPlace(screens: ScreenPlace.Screen.all)
        let origin = place.origin(of: frame.size, at: anchor ?? .pointer(pointer))
        if let origin { setFrameOrigin(origin) }
        if isDragging {
            orderFrontRegardless()
        } else {
            NSApp.activate(ignoringOtherApps: true)
            makeKeyAndOrderFront(nil)
        }
    }

    func windowDidEndLiveResize(_ notification: Notification) {
        model?.resizeFloat(id, to: frame.size)
    }

    private func takeResizing() {
        let isResizable = model?.floatLook(of: id) != nil
        guard isResizable != styleMask.contains(.resizable) else { return }
        if isResizable { styleMask.insert(.resizable) } else { styleMask.remove(.resizable) }
        minSize = isResizable ? SpotTokens.floatMinSize : .zero
    }

    func fit(_ size: CGSize) {
        takeResizing()
        if size != frame.size {
            var next = NSRect(x: frame.minX, y: frame.maxY - size.height, width: size.width, height: size.height)
            if let area = screen?.visibleFrame {
                if next.minY < area.minY { next.origin.y = area.minY }
                if isVisible, next.maxX > area.maxX { next.origin.x = max(area.minX, area.maxX - next.width) }
            }
            setFrame(next, display: true)
        }
        if let entry = model?.card(id: id) { take(SurfaceEdge(float: entry.kind, size: entry.size)) }
    }

    static func make(model: SpotsModel, id: String, at anchor: FloatAnchor?) -> SpotFloatPanel {
        let panel = SpotFloatPanel(
            contentRect: NSRect(x: 0, y: 0, width: SpotTokens.panelWidth, height: SpotTokens.cell),
            styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        panel.model = model
        panel.id = id
        panel.anchor = anchor
        panel.delegate = panel
        panel.isMovableByWindowBackground = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.take(clear: SpotFloatView(model: model, id: id, isHung: anchor?.hangs == true) { [weak panel] in panel?.fit($0) }, hasShadow: true)
        return panel
    }
}
