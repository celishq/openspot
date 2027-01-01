import AppKit
import OpenspotCore
import SwiftUI

final class FloatMenuWindow: NSPanel {
    private let model: SpotsModel
    private var id = ""
    private weak var float: (any FloatFrame)?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    private init(model: SpotsModel) {
        self.model = model
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
    }

    static func make(model: SpotsModel) -> FloatMenuWindow {
        let window = FloatMenuWindow(model: model)
        window.take(clear: FloatMenuView(model: model) { [weak window] in window?.place($0) }, hasShadow: true)
        return window
    }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .flagsChanged { model.hold(event.keyModifiers) }
        if event.type == .keyDown, let key = event.actionKey, !textKeeps(key), model.handleFloatKey(key, in: id) { return }
        super.sendEvent(event)
    }

    override func resignKey() {
        super.resignKey()
        guard isVisible, model.menuHome == .float(id) else { return }
        model.leaveMenu()
        DispatchQueue.main.async { [weak float] in
            if let float, !float.isKeyWindow { float.resignKey() }
        }
    }

    func show(beside row: CGRect, over float: any FloatFrame, of id: String) {
        guard let menu = model.menu else { return hide() }
        self.id = id
        self.float = float
        model.placeMenu(ActionMenuFrame(item: row, menu: menu, bounds: float.screenBounds))
        if let frame = model.menuFrame { place(frame.rect(of: menu)) }
        take(SurfaceEdge(radius: SpotActionMenuView.radius))
        level = float.level
        if parent !== float {
            parent?.removeChildWindow(self)
            float.addChildWindow(self, ordered: .above)
        }
        makeKeyAndOrderFront(nil)
    }

    func hide() {
        guard isVisible else { return }
        let wasKey = isKeyWindow
        parent?.removeChildWindow(self)
        orderOut(nil)
        if wasKey { float?.makeKey() }
    }

    private func place(_ rect: CGRect) {
        guard let corner = float?.contentCorner else { return }
        setFrame(NSRect(x: corner.x + rect.minX, y: corner.y - rect.maxY, width: rect.width, height: rect.height), display: isVisible)
    }
}
