import AppKit
import SwiftUI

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
    private var desk = Desk(displays: [.zero], window: .zero)
    private var before: CGRect?
    private var app: NSRunningApplication?
    private var panel: BoardPanel?
    private var shade: Shade?
    private var mark: Mark?
    private var state: BoardState?
    private var monitor: Any?
    private var landing: Shade?
    private var zone: Zone?
    private var picked: ((Choice?) -> Void)?

    /// Shows the board for the front window, or does nothing while it shows. `before` is what ⌘Z puts back.
    /// With a zone, the board chooses the area of the zone and moves no window.
    func show(_ front: Front, before: CGRect?, zone: Zone? = nil, picked: @escaping (Choice?) -> Void) {
        guard panel == nil else { return }
        self.picked = picked
        self.before = zone == nil ? before : nil
        self.zone = zone
        app = front.app
        desk = Desk(displays: front.displays.isEmpty ? [.zero] : front.displays, window: front.window?.frame ?? .zero)
        if let area = zone?.area { desk.start(from: area) }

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

    /// Fades the shade of the last area.
    func land() {
        landing?.fade()
        landing = nil
    }

    /// The frame counted from the bottom left of the main display, as AppKit does.
    private func flipped(_ frame: CGRect) -> CGRect {
        CGRect(x: frame.minX, y: (NSScreen.screens.first?.frame.maxY ?? 0) - frame.maxY, width: frame.width, height: frame.height)
    }

    /// Lays the board and the shade on the display of the area, in that display's proportions.
    private func layOut() {
        let display = flipped(desk.display)
        shade?.hide()
        shade = Shade(display: display, origin: mark == nil ? nil : flipped(desk.window))
        let width = Look.width - Look.padding * 2
        let room = CGSize(width: width, height: min((width * display.height / max(display.width, 1)).rounded(), 400))
        let grid = PointerGrid(frame: CGRect(origin: .zero, size: room), columns: Self.columns, rows: Self.rows)
        grid.change = { [unowned self] corners, final in
            if let (from, to) = corners { desk.point(from: from, to: to, columns: Self.columns, rows: Self.rows) } else { desk.leave() }
            if final { apply() } else { draw() }
        }
        let state = BoardState(icon: zone == nil ? app?.icon : nil, name: zone.map { $0.id == nil ? "New Zone" : $0.name } ?? app?.localizedName ?? "Window", grid: grid, use: zone == nil ? .place : .choose, putsBack: before != nil)
        self.state = state
        draw()

        let content = NSHostingView(rootView: BoardView(state: state, close: { [unowned self] in finish(nil) }, save: { [unowned self] in keep() }, back: { [unowned self] in turn(toName: false) }))
        content.sizingOptions = []
        let sheet = Look.sheet(room)
        let size = CGSize(width: Look.width + Look.margin * 2, height: sheet + Look.gap + Look.pill + Look.margin * 2)
        let bottom = display.midY - sheet / 2 - size.height + Look.margin + sheet
        panel?.setFrame(CGRect(x: (display.midX - size.width / 2).rounded(), y: bottom.rounded(), width: size.width, height: size.height), display: false)
        panel?.contentView = content
        if let panel { content.addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: panel)) }
    }

    private func draw() {
        state?.area = desk.area
        shade?.show(desk.area)
        state?.words = desk.area?.words ?? Self.start
    }

    /// Takes a key of the board, and says whether it is one.
    func press(_ event: NSEvent) -> Bool {
        let held = event.modifierFlags.intersection([.command, .control, .option, .shift])
        if state?.naming == true {
            switch (event.keyCode, held) {
            case (53, []): turn(toName: false)
            case (36, []), (76, []), (1, .command): keep()
            default: return false
            }
            return true
        }
        if let way = Self.ways[event.keyCode] {
            guard let act: Desk.Act = held.isEmpty ? .place : held == .shift ? .size : held == .option ? .slide : nil else { return false }
            let index = desk.index
            desk.press(act, way)
            if desk.index == index { draw() } else { layOut() }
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

    /// Keeps the area of a zone that has an action, or asks for the name of a new one.
    private func save() {
        guard let area = desk.area else {
            state?.words = Self.none
            return
        }
        if let zone, zone.id != nil { return finish(.save(Zone(id: zone.id, name: zone.name, area: area))) }
        desk.start(from: area)
        state?.zoneName = area.name
        turn(toName: true)
    }

    private func turn(toName naming: Bool) {
        state?.naming = naming
        if !naming { panel?.makeFirstResponder(nil) }
        draw()
    }

    private func keep() {
        let name = state?.zoneName.trimmingCharacters(in: .whitespaces) ?? ""
        guard let area = desk.area, !name.isEmpty else { return }
        finish(.save(Zone(name: name, area: area)))
    }

    private func putBack() {
        guard let before else {
            state?.words = "Nothing to put back"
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
