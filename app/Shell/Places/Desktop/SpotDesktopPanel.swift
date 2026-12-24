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
        var press: NSEvent?
    }

    private let id: String
    private let model: SpotsModel
    private let hover = DesktopHover()
    private let drop: (CGRect, SpotSize) -> Void
    private var size: SpotSize
    private var grab: Grab?

    init(model: SpotsModel, card: DesktopCard, frame: CGRect, drop: @escaping (CGRect, SpotSize) -> Void) {
        id = card.id
        self.model = model
        self.drop = drop
        size = card.size
        super.init(contentRect: Self.window(around: frame), styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView], backing: .buffered, defer: false)
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        canHide = false
        isOpaque = false
        backgroundColor = .clear
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        let content = FirstClickView(rootView: cardView)
        content.sizingOptions = []
        contentView = content
        hover.watch(content)
        show(card, at: frame)
    }

    private static func window(around card: CGRect) -> CGRect {
        card.insetBy(dx: -SpotTokens.desktopMarkRoom, dy: -SpotTokens.desktopMarkRoom)
    }

    private var card: CGRect {
        frame.insetBy(dx: SpotTokens.desktopMarkRoom, dy: SpotTokens.desktopMarkRoom)
    }

    private var cardView: SpotDesktopCardView {
        SpotDesktopCardView(model: model, id: id, size: size, hover: hover, onDrag: { [weak self] in self?.follow() }, onDrop: { [weak self] in self?.land() })
    }

    func show(_ next: DesktopCard, at frame: CGRect) {
        let nextLevel = next.isInFront ? NSWindow.Level.floating : NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        if level != nextLevel { level = nextLevel }
        if grab == nil { fit(next.size, in: frame) }
    }

    private func fit(_ next: SpotSize, in card: CGRect) {
        if card != self.card { setFrame(Self.window(around: card), display: true) }
        if next != size {
            size = next
            (contentView as? FirstClickView)?.rootView = cardView
        }
        invalidateShadow()
    }

    private func follow() {
        let pointer = NSEvent.mouseLocation
        let held = grab ?? Grab(pointer: pointer, frame: card, sizes: nil)
        grab = held
        let move = CGSize(width: pointer.x - held.pointer.x, height: pointer.y - held.pointer.y)
        guard let sizes = held.sizes else { return setFrameOrigin(Self.window(around: held.frame.offsetBy(dx: move.width, dy: move.height)).origin) }
        let next = sizes.nearest(to: sizes.corner(movedBy: CGSize(width: move.width, height: -move.height)))
        guard next != size, let rect = sizes.rect(of: next) else { return }
        fit(next, in: CGRect(x: held.frame.minX, y: held.frame.maxY - rect.height, width: rect.width, height: rect.height))
    }

    private func land() {
        guard grab != nil else { return }
        grab = nil
        drop(card, size)
    }

    private func resize(with event: NSEvent) -> Bool {
        switch event.type {
        case .leftMouseDown:
            guard asksResize(event), let sizes = model.desktopSizes(of: id), sizes.choices.count > 1 else { return false }
            grab = Grab(pointer: NSEvent.mouseLocation, frame: card, sizes: sizes, press: event)
        case .leftMouseDragged:
            guard let grab, grab.sizes != nil else { return false }
            let pointer = NSEvent.mouseLocation
            if grab.press != nil, hypot(pointer.x - grab.pointer.x, pointer.y - grab.pointer.y) < SpotTokens.dragStart { return true }
            self.grab?.press = nil
            follow()
        case .leftMouseUp:
            guard let grab, grab.sizes != nil else { return false }
            guard let press = grab.press else {
                land()
                return true
            }
            self.grab = nil
            super.sendEvent(press)
            super.sendEvent(event)
        default:
            return false
        }
        return true
    }

    private func asksResize(_ event: NSEvent) -> Bool {
        guard !event.modifierFlags.contains(.command) else { return true }
        let point = convertPoint(toScreen: event.locationInWindow)
        let side = SpotTokens.resizeHandle
        return CGRect(x: card.maxX - side, y: card.minY, width: side, height: side).contains(point)
    }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .leftMouseDown || event.type == .rightMouseDown { model.touchDesktopCard(id) }
        let asksMenu = event.type == .rightMouseDown || event.type == .leftMouseDown && event.modifierFlags.contains(.control)
        guard asksMenu, let view = contentView else {
            if !resize(with: event) { super.sendEvent(event) }
            return
        }
        NSMenu.popUpContextMenu(DesktopMenu(model: model, card: id), with: event, for: view)
    }
}
