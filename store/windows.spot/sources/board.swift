import AppKit

/// The tinted block on the desktop that shows where the window goes. Its frames count from the top left of its area.
final class Shade {
    private let window: NSWindow
    private let block = CALayer()
    private let area: CGRect

    init(area: CGRect) {
        self.area = area
        window = NSWindow(contentRect: area, styleMask: .borderless, backing: .buffered, defer: false)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.ignoresMouseEvents = true
        window.level = .floating
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        let content = NSView(frame: CGRect(origin: .zero, size: area.size))
        content.wantsLayer = true
        block.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(0.28).cgColor
        block.borderColor = NSColor.controlAccentColor.withAlphaComponent(0.8).cgColor
        block.borderWidth = 2
        block.cornerRadius = 10
        block.cornerCurve = .continuous
        block.opacity = 0
        content.layer?.addSublayer(block)
        window.contentView = content
    }

    /// Moves the block here, and shows it the first time. Only the layer moves, so each step costs one composite.
    func show(_ next: Block?) {
        guard let next else {
            block.opacity = 0
            return
        }
        let down = next.frame(in: CGRect(origin: .zero, size: area.size))
        let target = CGRect(x: down.minX, y: area.height - down.maxY, width: down.width, height: down.height)
        CATransaction.begin()
        if block.opacity == 0 {
            CATransaction.setDisableActions(true)
            block.frame = target
            CATransaction.commit()
            CATransaction.begin()
            CATransaction.setAnimationDuration(0.12)
            block.opacity = 1
        } else {
            CATransaction.setAnimationDuration(0.14)
            CATransaction.setAnimationTimingFunction(CAMediaTimingFunction(name: .easeOut))
            block.frame = target
        }
        CATransaction.commit()
        window.orderFrontRegardless()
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

/// The cells of the board, which the person hovers, presses and drags over. It draws the block it is given, and hands on
/// the block under the pointer, or nil when the pointer leaves.
final class Cells: NSView {
    var change: (Block?, Bool) -> Void = { _, _ in }
    private let columns: Int
    private let rows: Int
    private let gap: CGFloat = 5
    private var dots: [CALayer] = []
    private let mark = CALayer()
    private var anchor: (Int, Int)?
    private var hover: (Int, Int)?

    init(frame: CGRect, columns: Int, rows: Int) {
        self.columns = columns
        self.rows = rows
        super.init(frame: frame)
        wantsLayer = true
        mark.cornerRadius = 9
        mark.cornerCurve = .continuous
        mark.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(0.5).cgColor
        mark.actions = ["bounds": NSNull(), "position": NSNull(), "hidden": NSNull()]
        layer?.addSublayer(mark)
        let cell = CGSize(width: (bounds.width + gap) / CGFloat(columns), height: (bounds.height + gap) / CGFloat(rows))
        for index in 0..<columns * rows {
            let dot = CALayer()
            dot.actions = ["backgroundColor": NSNull(), "bounds": NSNull(), "cornerRadius": NSNull()]
            dot.position = CGPoint(x: (CGFloat(index % columns) + 0.5) * cell.width - gap / 2, y: (CGFloat(index / columns) + 0.5) * cell.height - gap / 2)
            layer?.addSublayer(dot)
            dots.append(dot)
        }
        show(nil)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
    }

    required init?(coder: NSCoder) { nil }

    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    func show(_ block: Block?) {
        mark.isHidden = block == nil
        if let block {
            let whole = CGSize(width: bounds.width + gap, height: bounds.height + gap)
            mark.frame = CGRect(x: block.x.start * whole.width, y: block.y.start * whole.height, width: block.x.length * whole.width - gap, height: block.y.length * whole.height - gap)
        }
        for dot in dots {
            let inside = block != nil && mark.frame.contains(dot.position)
            let side: CGFloat = inside ? 7 : 5
            dot.bounds = CGRect(x: 0, y: 0, width: side, height: side)
            dot.cornerRadius = side / 2
            dot.backgroundColor = NSColor(white: 1, alpha: inside ? 0.95 : 0.32).cgColor
        }
    }

    private func cell(at event: NSEvent) -> (Int, Int) {
        let point = convert(event.locationInWindow, from: nil)
        let column = Int(point.x / (bounds.width + gap) * CGFloat(columns)), row = Int(point.y / (bounds.height + gap) * CGFloat(rows))
        return (min(max(column, 0), columns - 1), min(max(row, 0), rows - 1))
    }

    private func take(_ event: NSEvent, final: Bool = false) {
        let now = cell(at: event)
        guard final || hover.map({ $0 != now }) ?? true else { return }
        hover = now
        change(Block(columns: columns, rows: rows, from: anchor ?? now, to: now), final)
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

/// The board at the centre of the window's display, with the shade on the desktop behind it. It hands the frame to the
/// one who showed it, and keeps the shade where the window goes until `land`. Escape, the close button or a click
/// elsewhere hides it with no frame.
final class Board: NSObject, NSWindowDelegate {
    static let columns = 6
    static let rows = 6
    private static let hint = "↩ Place    ⇧ Size    ⌥ Move    ⌘Z Put Back"
    private static let start = "Drag, or press an arrow key"
    private static let ways: [UInt16: Desk.Way] = [123: .left, 124: .right, 125: .down, 126: .up]
    private let width: CGFloat = 300
    private var desk = Desk(areas: [.zero], window: .zero)
    private var chosen: Block?
    private var before: CGRect?
    private var icon: NSImage?
    private var panel: BoardPanel?
    private var shade: Shade?
    private var cells: Cells?
    private var caption: NSTextField?
    private var monitor: Any?
    private var landing: Shade?
    private var picked: ((CGRect?) -> Void)?

    /// Shows the board for the front window, or does nothing while it shows. `before` is what ⌘Z puts back.
    func show(_ front: Front, before: CGRect?, picked: @escaping (CGRect?) -> Void) {
        guard panel == nil else { return }
        self.picked = picked
        self.before = before
        icon = front.app?.icon
        chosen = nil
        desk = Desk(areas: front.areas.isEmpty ? [.zero] : front.areas, window: front.window?.frame ?? .zero)

        let panel = BoardPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .floating
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.appearance = NSAppearance(named: .vibrantDark)
        panel.press = { [unowned self] in press($0) }
        self.panel = panel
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

    /// Lays the board and the shade on the display of the block, in that display's proportions.
    private func layOut() {
        let top = NSScreen.screens.first?.frame.maxY ?? 0
        let area = CGRect(x: desk.area.minX, y: top - desk.area.maxY, width: desk.area.width, height: desk.area.height)
        shade?.hide()
        shade = Shade(area: area)
        let pad: CGFloat = 16, head: CGFloat = 78, foot: CGFloat = 38
        let room = CGSize(width: width - pad * 2, height: min(((width - pad * 2) * area.height / max(area.width, 1)).rounded(), 400))
        let size = CGSize(width: width, height: head + room.height + foot)
        panel?.setFrame(CGRect(x: (area.midX - size.width / 2).rounded(), y: (area.midY - size.height / 2).rounded(), width: size.width, height: size.height), display: false)

        let glass = NSVisualEffectView(frame: CGRect(origin: .zero, size: size))
        glass.material = .hudWindow
        glass.blendingMode = .behindWindow
        glass.state = .active
        glass.maskImage = Self.mask(radius: 22)
        let picture = NSImageView(frame: CGRect(x: (size.width - 32) / 2, y: size.height - 14 - 32, width: 32, height: 32))
        picture.image = icon
        glass.addSubview(picture)
        let caption = label(Self.start, .systemFont(ofSize: 12, weight: .semibold), .labelColor, y: size.height - 14 - 32 - 22)
        glass.addSubview(caption)
        glass.addSubview(label(Self.hint, .systemFont(ofSize: 11), .secondaryLabelColor, y: 11))
        let close = NSButton(title: "✕", target: self, action: #selector(closeBoard))
        close.isBordered = false
        close.font = .systemFont(ofSize: 11, weight: .medium)
        close.contentTintColor = .secondaryLabelColor
        close.frame = CGRect(x: size.width - 30, y: size.height - 30, width: 20, height: 20)
        glass.addSubview(close)
        let cells = Cells(frame: CGRect(x: pad, y: foot, width: room.width, height: room.height), columns: Self.columns, rows: Self.rows)
        cells.change = { [unowned self] block, final in
            desk.block = block ?? chosen
            if final { apply() } else { draw() }
        }
        glass.addSubview(cells)
        self.caption = caption
        self.cells = cells
        panel?.contentView = glass
        if let panel { glass.addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: panel)) }
        draw()
    }

    private func label(_ text: String, _ font: NSFont, _ color: NSColor, y: CGFloat) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.font = font
        label.textColor = color
        label.alignment = .center
        label.frame = CGRect(x: 8, y: y, width: width - 16, height: 16)
        return label
    }

    private func draw() {
        cells?.show(desk.block)
        shade?.show(desk.block)
        caption?.stringValue = desk.block?.words ?? Self.start
    }

    /// Takes a key of the board, and says whether it is one.
    func press(_ event: NSEvent) -> Bool {
        let held = event.modifierFlags.intersection([.command, .control, .option, .shift])
        if let way = Self.ways[event.keyCode] {
            guard let act: Desk.Act = held.isEmpty ? .place : held == .shift ? .size : held == .option ? .slide : nil else { return false }
            let display = desk.display
            desk.press(act, way)
            chosen = desk.block
            if desk.display == display { draw() } else { layOut() }
            return true
        }
        switch (event.keyCode, held) {
        case (53, []): finish(nil)
        case (36, []), (76, []): apply()
        case (6, .command): putBack()
        default: return false
        }
        return true
    }

    private func apply() {
        if let frame = desk.frame { finish(frame) }
    }

    private func putBack() {
        guard let before else {
            caption?.stringValue = "Nothing to put back"
            return
        }
        shade?.show(nil)
        finish(before)
    }

    /// A stretchable rounded shape, so the blur, the window's shape and its shadow all keep the same corners.
    private static func mask(radius: CGFloat) -> NSImage {
        let side = radius * 2 + 1
        let image = NSImage(size: CGSize(width: side, height: side), flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
        image.resizingMode = .stretch
        return image
    }

    @objc private func closeBoard() { finish(nil) }

    func windowDidResignKey(_ notification: Notification) { finish(nil) }

    private func finish(_ frame: CGRect?) {
        guard let panel else { return }
        self.panel = nil
        panel.delegate = nil
        panel.orderOut(nil)
        if frame != nil { landing = shade } else { shade?.hide() }
        shade = nil
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        let done = picked
        picked = nil
        done?(frame)
    }
}
