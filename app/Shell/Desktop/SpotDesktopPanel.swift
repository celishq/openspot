import AppKit
import OpenspotCore
import SwiftUI

final class SpotDesktopPanel: NSPanel {
    private final class FirstClickView: NSHostingView<SpotDesktopCardView> {
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    }

    private var id = ""
    private var model: SpotsModel?
    private var grab: CGPoint?
    private var drop: (CGRect) -> Void = { _ in }
    private(set) var isInFront = false

    static func make(model: SpotsModel, card: DesktopCard, frame: CGRect, drop: @escaping (CGRect) -> Void) -> SpotDesktopPanel {
        let panel = SpotDesktopPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView], backing: .buffered, defer: false)
        panel.id = card.id
        panel.model = model
        panel.drop = drop
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        panel.canHide = false
        let view = SpotDesktopCardView(model: model, id: card.id, onDrag: { [weak panel] in panel?.follow() }, onDrop: { [weak panel] in panel?.land() })
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        let content = FirstClickView(rootView: view)
        content.sizingOptions = []
        panel.contentView = content
        panel.show(card, at: frame)
        return panel
    }

    func show(_ card: DesktopCard, at frame: CGRect) {
        isInFront = card.isInFront
        let next = card.isInFront ? NSWindow.Level.floating : NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        if level != next { level = next }
        if grab == nil, frame != self.frame { setFrame(frame, display: true) }
        take(SurfaceEdge(card: card.size))
    }

    private func follow() {
        let pointer = NSEvent.mouseLocation
        let held = grab ?? CGPoint(x: pointer.x - frame.minX, y: pointer.y - frame.minY)
        grab = held
        setFrameOrigin(NSPoint(x: pointer.x - held.x, y: pointer.y - held.y))
    }

    private func land() {
        guard grab != nil else { return }
        grab = nil
        drop(frame)
    }

    override func sendEvent(_ event: NSEvent) {
        let asksMenu = event.type == .rightMouseDown || event.type == .leftMouseDown && event.modifierFlags.contains(.control)
        guard asksMenu, let model, let view = contentView else { return super.sendEvent(event) }
        NSMenu.popUpContextMenu(DesktopMenu(model: model, card: id, isInFront: isInFront), with: event, for: view)
    }
}
