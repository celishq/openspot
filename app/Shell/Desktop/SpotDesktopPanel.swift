import AppKit
import OpenspotCore
import SwiftUI

final class SpotDesktopPanel: NSPanel {
    private final class FirstClickView: NSHostingView<SpotDesktopCardView> {
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    }

    private struct Grab {
        let pointer: CGPoint
        let frame: CGRect
        let sizes: SizeChoice?
    }

    private let id: String
    private let model: SpotsModel
    private let drop: (CGRect, SpotSize) -> Void
    private var card: DesktopCard
    private var size: SpotSize
    private var grab: Grab?

    init(model: SpotsModel, card: DesktopCard, frame: CGRect, drop: @escaping (CGRect, SpotSize) -> Void) {
        id = card.id
        self.model = model
        self.card = card
        self.drop = drop
        size = card.size
        super.init(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView], backing: .buffered, defer: false)
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        canHide = false
        isOpaque = false
        backgroundColor = .clear
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        let content = FirstClickView(rootView: cardView)
        content.sizingOptions = []
        contentView = content
        show(card, at: frame)
    }

    private var cardView: SpotDesktopCardView {
        SpotDesktopCardView(model: model, id: id, size: size, onDrag: { [weak self] in self?.follow() }, onDrop: { [weak self] in self?.land() })
    }

    func show(_ next: DesktopCard, at frame: CGRect) {
        card = next
        let nextLevel = next.isInFront ? NSWindow.Level.floating : NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        if level != nextLevel { level = nextLevel }
        if grab == nil { fit(next.size, in: frame) }
    }

    private func fit(_ next: SpotSize, in frame: CGRect) {
        if frame != self.frame { setFrame(frame, display: true) }
        if next != size {
            size = next
            (contentView as? FirstClickView)?.rootView = cardView
        }
        take(SurfaceEdge(card: next))
    }

    private func follow() {
        let pointer = NSEvent.mouseLocation
        let held = grab ?? Grab(pointer: pointer, frame: frame, sizes: NSEvent.modifierFlags.contains(.command) ? model.desktopSizes(of: id) : nil)
        grab = held
        let move = CGSize(width: pointer.x - held.pointer.x, height: pointer.y - held.pointer.y)
        guard let sizes = held.sizes else { return setFrameOrigin(NSPoint(x: held.frame.minX + move.width, y: held.frame.minY + move.height)) }
        let next = sizes.nearest(to: sizes.corner(movedBy: CGSize(width: move.width, height: -move.height)))
        guard next != size, let rect = sizes.rect(of: next) else { return }
        fit(next, in: CGRect(x: held.frame.minX, y: held.frame.maxY - rect.height, width: rect.width, height: rect.height))
    }

    private func land() {
        guard grab != nil else { return }
        grab = nil
        drop(frame, size)
    }

    override func sendEvent(_ event: NSEvent) {
        let asksMenu = event.type == .rightMouseDown || event.type == .leftMouseDown && event.modifierFlags.contains(.control)
        guard asksMenu, let view = contentView else { return super.sendEvent(event) }
        NSMenu.popUpContextMenu(DesktopMenu(model: model, card: id, isInFront: card.isInFront), with: event, for: view)
    }
}
