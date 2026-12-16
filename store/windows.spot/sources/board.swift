import AppKit
import SwiftUI

/// A clear window that draws one layer over the desktop, under the board, and lets each click through.
final class Veil: NSWindow {
    init(frame: CGRect, layer: CALayer) {
        super.init(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        ignoresMouseEvents = true
        level = NSWindow.Level(NSWindow.Level.floating.rawValue - 1)
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        let content = NSView(frame: CGRect(origin: .zero, size: frame.size))
        content.wantsLayer = true
        content.layer?.addSublayer(layer)
        contentView = content
    }
}

/// The tint and the dashed edge on the window that the board moves.
final class Mark {
    private let window: NSWindow

    init(frame: CGRect) {
        let edge = CAShapeLayer()
        let room = CGRect(origin: .zero, size: frame.size)
        edge.frame = room
        edge.path = CGPath(roundedRect: room.insetBy(dx: 1, dy: 1), cornerWidth: min(16, room.width / 2 - 1), cornerHeight: min(16, room.height / 2 - 1), transform: nil)
        edge.fillColor = NSColor.controlAccentColor.withAlphaComponent(0.14).cgColor
        edge.strokeColor = NSColor.controlAccentColor.withAlphaComponent(0.8).cgColor
        edge.lineWidth = 2
        edge.lineDashPattern = [7, 5]
        window = Veil(frame: frame, layer: edge)
    }

    func show() { window.orderFrontRegardless() }
    func hide() { window.orderOut(nil) }
}

/// The tinted block on the desktop that shows where the window goes. Its frames count from the top left of its area.
/// The block comes out of `origin`, the frame of the window that moves, when there is one.
final class Shade {
    private let window: NSWindow
    private let block = CALayer()
    private let area: CGRect
    private let origin: CGRect?

    init(area: CGRect, origin: CGRect?) {
        self.area = area
        self.origin = origin?.offsetBy(dx: -area.minX, dy: -area.minY)
        block.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(0.28).cgColor
        block.borderColor = NSColor.controlAccentColor.withAlphaComponent(0.8).cgColor
        block.borderWidth = 2
        block.cornerRadius = 10
        block.cornerCurve = .continuous
        block.opacity = 0
        window = Veil(frame: area, layer: block)
    }

    /// Moves the block here, and shows it the first time. Only the layer moves, so each step costs one composite.
    func show(_ next: Block?) {
        guard let next else {
            block.opacity = 0
            return
        }
        let down = next.frame(in: CGRect(origin: .zero, size: area.size))
        let target = CGRect(x: down.minX, y: area.height - down.maxY, width: down.width, height: down.height)
        let isFirst = block.opacity == 0
        CATransaction.begin()
        if isFirst {
            CATransaction.setDisableActions(true)
            block.frame = origin ?? target
            CATransaction.commit()
            window.orderFrontRegardless()
            CATransaction.flush()
            CATransaction.begin()
        }
        CATransaction.setAnimationDuration(isFirst ? 0.25 : 0.14)
        CATransaction.setAnimationTimingFunction(CAMediaTimingFunction(name: .easeOut))
        block.opacity = 1
        block.frame = target
        CATransaction.commit()
    }

    func hide() {
        window.orderOut(nil)
    }

    /// Fades the block out, then hides its window.
    func fade() {
        CATransaction.begin()
        CATransaction.setAnimationDuration(0.15)
        CATransaction.setCompletionBlock { [window] in window.orderOut(nil) }
        block.opacity = 0
        CATransaction.commit()
    }
}

/// The cells of the board, which the person hovers, presses and drags over. It draws nothing, and hands on the cells under
/// the pointer, or nil when the pointer leaves.
final class Cells: NSView {
    var change: ((from: (Int, Int), to: (Int, Int))?, Bool) -> Void = { _, _ in }
    private let columns: Int
    private let rows: Int
    private var anchor: (Int, Int)?
    private var hover: (Int, Int)?

    init(frame: CGRect, columns: Int, rows: Int) {
        self.columns = columns
        self.rows = rows
        super.init(frame: frame)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
    }

    required init?(coder: NSCoder) { nil }

    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    private func cell(at event: NSEvent) -> (Int, Int) {
        let point = convert(event.locationInWindow, from: nil)
        let column = Int(point.x / (bounds.width + Look.cellGap) * CGFloat(columns)), row = Int(point.y / (bounds.height + Look.cellGap) * CGFloat(rows))
        return (min(max(column, 0), columns - 1), min(max(row, 0), rows - 1))
    }

    private func take(_ event: NSEvent, final: Bool = false) {
        let now = cell(at: event)
        guard final || hover.map({ $0 != now }) ?? true else { return }
        hover = now
        change((anchor ?? now, now), final)
    }

    override func mouseMoved(with event: NSEvent) {
        guard anchor == nil else { return }
        guard bounds.contains(convert(event.locationInWindow, from: nil)) else { return mouseExited(with: event) }
        take(event)
    }

    override func mouseExited(with event: NSEvent) {
        guard anchor == nil, hover != nil else { return }
        hover = nil
        change(nil, false)
    }

    override func mouseDown(with event: NSEvent) {
        hover = nil
        anchor = cell(at: event)
        take(event)
    }

    override func mouseDragged(with event: NSEvent) {
        if anchor != nil { take(event) }
    }

    override func mouseUp(with event: NSEvent) {
        if anchor != nil { take(event, final: true) }
    }
}

/// A panel that takes keys without making its app active, so the front app and its window stay in front.
final class BoardPanel: NSPanel {
    var press: (NSEvent) -> Bool = { _ in false }

    override var canBecomeKey: Bool { true }

    override func keyDown(with event: NSEvent) {
        if !press(event) { super.keyDown(with: event) }
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        event.type == .keyDown && press(event) || super.performKeyEquivalent(with: event)
    }

    /// Keeps the arrow over the panel, as the front app stays active and would show its own cursor, such as a caret.
    override func sendEvent(_ event: NSEvent) {
        if [.mouseMoved, .mouseEntered, .leftMouseDown, .leftMouseDragged, .leftMouseUp].contains(event.type) { NSCursor.arrow.set() }
        super.sendEvent(event)
    }

    override func mouseMoved(with event: NSEvent) {}
}

/// What the person chose on the board: a frame for the front window, or a zone to keep.
enum Choice {
    case place(CGRect)
    case save(Zone)
}

/// The board at the centre of the window's display, with the shade on the desktop behind it. It hands the choice to the
/// one who showed it, and keeps the shade where the window goes until `land`. Escape, the close button or a click
/// elsewhere hides it with no choice.
final class Board: NSObject, NSWindowDelegate {
    static let columns = 6
    static let rows = 6
    private static let start = "Choose where it goes"
    private static let none = "Choose an area first"
    private static let ways: [UInt16: Desk.Way] = [123: .left, 124: .right, 125: .down, 126: .up]
    private var desk = Desk(areas: [.zero], window: .zero)
    private var before: CGRect?
    private var app: NSRunningApplication?
    private var panel: BoardPanel?
    private var shade: Shade?
    private var mark: Mark?
    private var face: Face?
    private var monitor: Any?
    private var landing: Shade?
    private var zone: Zone?
    private var picked: ((Choice?) -> Void)?

    /// Shows the board for the front window, or does nothing while it shows. `before` is what ⌘Z puts back.
    /// With a zone, the board chooses the block of the zone and moves no window.
    func show(_ front: Front, before: CGRect?, zone: Zone? = nil, picked: @escaping (Choice?) -> Void) {
        guard panel == nil else { return }
        self.picked = picked
        self.before = zone == nil ? before : nil
        self.zone = zone
        app = front.app
        desk = Desk(areas: front.areas.isEmpty ? [.zero] : front.areas, window: front.window?.frame ?? .zero)
        if let block = zone?.block { desk.start(from: block) }

        let panel = BoardPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .floating
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.press = { [unowned self] in press($0) }
        self.panel = panel
        if zone == nil, let window = front.window {
            mark = Mark(frame: flipped(window.frame))
            mark?.show()
        }
        layOut()
        panel.delegate = self
        panel.makeKeyAndOrderFront(nil)
        NSCursor.arrow.set()
        monitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [unowned self] _ in finish(nil) }
    }

    func hide() {
        finish(nil)
    }

    /// Fades the shade of the last block.
    func land() {
        landing?.fade()
        landing = nil
    }

    /// The frame counted from the bottom left of the main display, as AppKit does.
    private func flipped(_ frame: CGRect) -> CGRect {
        CGRect(x: frame.minX, y: (NSScreen.screens.first?.frame.maxY ?? 0) - frame.maxY, width: frame.width, height: frame.height)
    }

    /// Lays the board and the shade on the display of the block, in that display's proportions.
    private func layOut() {
        let area = flipped(desk.area)
        shade?.hide()
        shade = Shade(area: area, origin: mark == nil ? nil : flipped(desk.window))
        let width = Look.width - Look.padding * 2
        let room = CGSize(width: width, height: min((width * area.height / max(area.width, 1)).rounded(), 400))
        let cells = Cells(frame: CGRect(origin: .zero, size: room), columns: Self.columns, rows: Self.rows)
        cells.change = { [unowned self] corners, final in
            if let (from, to) = corners { desk.point(from: from, to: to, columns: Self.columns, rows: Self.rows) } else { desk.leave() }
            if final { apply() } else { draw() }
        }
        let face = Face(icon: zone == nil ? app?.icon : nil, name: zone.map { $0.id == nil ? "New Zone" : $0.name } ?? app?.localizedName ?? "Window", cells: cells, use: zone == nil ? .place : .choose, putsBack: before != nil)
        self.face = face
        draw()

        let content = NSHostingView(rootView: FaceView(face: face, close: { [unowned self] in finish(nil) }, save: { [unowned self] in keep() }, back: { [unowned self] in turn(toName: false) }))
        content.sizingOptions = []
        let sheet = Look.sheet(room)
        let size = CGSize(width: Look.width + Look.margin * 2, height: sheet + Look.gap + Look.pill + Look.margin * 2)
        let bottom = area.midY - sheet / 2 - size.height + Look.margin + sheet
        panel?.setFrame(CGRect(x: (area.midX - size.width / 2).rounded(), y: bottom.rounded(), width: size.width, height: size.height), display: false)
        panel?.contentView = content
        if let panel { content.addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: panel)) }
    }

    private func draw() {
        face?.block = desk.block
        shade?.show(desk.block)
        face?.words = desk.block?.words ?? Self.start
    }

    /// Takes a key of the board, and says whether it is one.
    func press(_ event: NSEvent) -> Bool {
        let held = event.modifierFlags.intersection([.command, .control, .option, .shift])
        if face?.naming == true {
            switch (event.keyCode, held) {
            case (53, []): turn(toName: false)
            case (36, []), (76, []), (1, .command): keep()
            default: return false
            }
            return true
        }
        if let way = Self.ways[event.keyCode] {
            guard let act: Desk.Act = held.isEmpty ? .place : held == .shift ? .size : held == .option ? .slide : nil else { return false }
            let display = desk.display
            desk.press(act, way)
            if desk.display == display { draw() } else { layOut() }
            return true
        }
        switch (event.keyCode, held) {
        case (53, []): finish(nil)
        case (36, []), (76, []): apply()
        case (1, .command): save()
        case (6, .command) where zone == nil: putBack()
        default: return false
        }
        return true
    }

    private func apply() {
        guard zone == nil else { return save() }
        if let frame = desk.frame { finish(.place(frame)) }
    }

    /// Keeps the block of a zone that has an action, or asks for the name of a new one.
    private func save() {
        guard let block = desk.block else {
            face?.words = Self.none
            return
        }
        if let zone, zone.id != nil { return finish(.save(Zone(id: zone.id, name: zone.name, block: block))) }
        desk.start(from: block)
        face?.zoneName = block.name
        turn(toName: true)
    }

    private func turn(toName naming: Bool) {
        face?.naming = naming
        if !naming { panel?.makeFirstResponder(nil) }
        draw()
    }

    private func keep() {
        let name = face?.zoneName.trimmingCharacters(in: .whitespaces) ?? ""
        guard let block = desk.block, !name.isEmpty else { return }
        finish(.save(Zone(name: name, block: block)))
    }

    private func putBack() {
        guard let before else {
            face?.words = "Nothing to put back"
            return
        }
        shade?.show(nil)
        finish(.place(before))
    }

    func windowDidResignKey(_ notification: Notification) { finish(nil) }

    private func finish(_ choice: Choice?) {
        guard let panel else { return }
        self.panel = nil
        panel.delegate = nil
        panel.orderOut(nil)
        if choice != nil { landing = shade } else { shade?.hide() }
        shade = nil
        mark?.hide()
        mark = nil
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        let done = picked
        picked = nil
        done?(choice)
    }
}
