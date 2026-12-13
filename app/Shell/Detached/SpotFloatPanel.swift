import AppKit
import OpenspotCore
import SwiftUI

final class SpotFloatPanel: NSPanel {
    private var model: SpotsModel?
    private var id = ""
    var item: NSRect?

    override var canBecomeKey: Bool { true }

    override func resignKey() {
        super.resignKey()
        guard let item, isVisible, !item.contains(NSEvent.mouseLocation) else { return }
        model?.land(id)
    }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, let model, let key = event.actionKey, !textKeeps(key), model.handleFloatKey(key, in: id) { return }
        super.sendEvent(event)
    }

    func show(at pointer: NSPoint, isDragging: Bool) {
        let place = ScreenPlace(screens: ScreenPlace.Screen.all)
        let origin = item.map { place.origin(ofDropdown: frame.size, under: $0) } ?? place.origin(of: frame.size, under: pointer)
        if let origin { setFrameOrigin(origin) }
        if isDragging {
            orderFrontRegardless()
        } else {
            NSApp.activate(ignoringOtherApps: true)
            makeKeyAndOrderFront(nil)
        }
    }

    func fit(_ size: CGSize) {
        if size != frame.size {
            var next = NSRect(x: frame.minX, y: frame.maxY - size.height, width: size.width, height: size.height)
            if let area = screen?.visibleFrame, next.minY < area.minY { next.origin.y = area.minY }
            setFrame(next, display: true)
        }
        if let entry = model?.card(id: id) { take(SurfaceEdge(float: entry.kind, size: entry.size)) }
    }

    static func make(model: SpotsModel, id: String, under item: NSRect?) -> SpotFloatPanel {
        let panel = SpotFloatPanel(
            contentRect: NSRect(x: 0, y: 0, width: SpotTokens.panelWidth, height: SpotTokens.cell),
            styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        panel.model = model
        panel.id = id
        panel.item = item
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.level = .floating
        panel.isReleasedWhenClosed = false
        panel.isMovableByWindowBackground = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        let view = NSHostingView(rootView: SpotFloatView(model: model, id: id, isHung: item != nil) { [weak panel] in panel?.fit($0) })
        view.sizingOptions = []
        panel.contentView = view
        return panel
    }
}
