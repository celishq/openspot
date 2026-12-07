import AppKit
import ObjectiveC
import OpenspotCore
import SwiftUI

final class SpotsPanel: NSPanel {
    private var model: SpotsModel?
    let place = SpotsWindowPlace()
    private var pressWatch: Task<Void, Never>?
    private var tap = ModifierTap()
    private var swipe = FlowSwipe()
    private var pressStage = 0
    private var isForceDragging = false
    private var screenBackdrop: SpotScreenBackdrop?
    private var restFrame: NSRect?
    private var reachFrame: NSRect?
    private var reached: CGRect?
    private var desktopRead: Task<Void, Never>?
    private var keptTop: CGPoint?
    private var isPlacing = false
    private var placedOrigin = NSPoint.zero
    private var drag: WindowDrag?
    private var dragPress: NSPoint?
    private var guides: SpotScreenGuides?
    private lazy var pointer = ToastPointer(area: { [weak self] in self?.clickFrame ?? .infinite }) { [weak self] inside in
        self?.ignoresMouseEvents = !inside
    }

    var contentFrame: NSRect {
        reachFrame ?? NSRect(x: frame.minX + place.left, y: frame.maxY - place.top - SpotTokens.windowHeight, width: SpotTokens.windowWidth, height: SpotTokens.windowHeight)
    }

    private var clickFrame: NSRect {
        guard NSEvent.pressedMouseButtons == 0, let model, let area = model.clickArea else { return .infinite }
        if let handle = model.handleArea.map(screenRect(of:)), handle.contains(NSEvent.mouseLocation) { return handle }
        return screenRect(of: area)
    }

    private func screenRect(of area: CGRect) -> NSRect {
        let panel = contentFrame
        return NSRect(x: panel.minX + area.minX, y: panel.maxY - area.maxY, width: area.width, height: area.height)
    }

    override var canBecomeKey: Bool { true }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard event.modifierFlags.isDisjoint(with: [.option, .control]), let key = event.actionKey else { return super.performKeyEquivalent(with: event) }
        if key == ActionKey(name: "v", isCommand: true), model?.isShown == true, model?.pasteSpot() == true { return true }
        if super.performKeyEquivalent(with: event) { return true }
        guard isKeyWindow, firstResponder is NSText, let item = EditMenu.item(of: key), let action = item.action,
              let target = NSApp.target(forAction: action, to: nil, from: item) as? NSResponder,
              (target as? NSUserInterfaceValidations)?.validateUserInterfaceItem(item) ?? true
        else { return false }
        return NSApp.sendAction(action, to: target, from: item)
    }

    func warm(then done: @escaping () -> Void) {
        hold()
        Task { @MainActor [weak self] in
            await self?.model?.waitForShows()
            self?.contentView?.layoutSubtreeIfNeeded()
            self?.displayIfNeeded()
            try? await Task.sleep(for: .seconds(2 * MotionTokens.fadeIn))
            if self?.model?.isWarming == true {
                self?.model?.isWarming = false
                self?.hide(then: done)
            } else {
                done()
            }
        }
    }

    func hold() {
        model?.isWarming = true
        alphaValue = 0
        ignoresMouseEvents = true
        open { orderFrontRegardless() }
    }

    private func endWarming() {
        model?.isWarming = false
        alphaValue = 1
        ignoresMouseEvents = false
    }

    func place(over app: NSRunningApplication?) {
        guard model?.isShown != true || model?.isWarming == true else { return }
        let screens = ScreenPlace.Screen.all
        let window = screens.count < 2 ? nil : SpotFrontWindow.frame(of: app)
        if restFrame == nil { reach(nil) }
        let rest = restFrame ?? frame
        let top = restFrame == nil ? keptTop : nil
        guard let origin = ScreenPlace(screens: screens).origin(of: rest.size, keptTop: top, window: window, pointer: NSEvent.mouseLocation) else { return }
        guard restFrame != nil else { return setFrameOrigin(origin) }
        restFrame = NSRect(origin: origin, size: rest.size)
        cover()
    }

    func show() {
        endWarming()
        open { makeKeyAndOrderFront(nil) }
        pointer.start()
    }

    func showForDrag() {
        endWarming()
        model?.prepareForDrag()
        open(forDrag: true) { orderFrontRegardless() }
        pointer.start()
    }

    private func open(forDrag: Bool = false, ordering order: () -> Void) {
        model?.panelWillShow(forDrag: forDrag)
        order()
        if model?.isWarming != true { screenBackdrop?.show(on: screen, below: self) }
    }

    private func takeBackdrop() {
        guard let model else { return }
        if SpotTokens.backdrop.reach == .screen {
            if screenBackdrop == nil { screenBackdrop = SpotScreenBackdrop.make(model: model) }
        } else if let screenBackdrop {
            screenBackdrop.close()
            self.screenBackdrop = nil
        }
    }

    private func readDesktop(of screen: NSScreen, in area: CGRect) {
        guard place.desktop?.screen != screen.frame else { return }
        desktopRead?.cancel()
        desktopRead = Task { @MainActor [weak self] in
            let sharp = Task { @MainActor in await DesktopPicture.read(for: screen, in: area) }
            if let glimpse = await DesktopPicture.glimpse(for: screen, in: area) { self?.show(glimpse, as: \.glimpse) }
            if let picture = await sharp.value { self?.show(picture, as: \.desktop) }
        }
    }

    private func show(_ picture: DesktopPicture, as part: ReferenceWritableKeyPath<SpotsWindowPlace, DesktopPicture?>) {
        guard !Task.isCancelled, restFrame != nil else { return }
        withAnimation(SpotMotion.coverFade) { place[keyPath: part] = picture }
    }

    func showsDrop(at point: NSPoint) -> Bool {
        guard let model, model.isShown else { return false }
        let height = model.panelHeight
        let panel = contentFrame
        return NSRect(x: panel.minX, y: panel.maxY - height, width: panel.width, height: height).contains(point)
    }

    private func resize(to frame: NSRect) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        setFrame(frame, display: false)
        contentView?.layoutSubtreeIfNeeded()
        displayIfNeeded()
        CATransaction.commit()
    }

    func hasRoomRight(of sheet: CGRect, for width: CGFloat) -> Bool {
        guard let area = screen?.visibleFrame else { return true }
        let rest = reachFrame ?? frame
        return rest.minX + sheet.maxX + width <= area.maxX || rest.minX + sheet.minX - width < area.minX
    }

    func reach(_ rect: CGRect?) {
        reached = rect
        guard restFrame == nil else { return }
        let rest = reachFrame ?? frame
        guard let rect else {
            guard reachFrame != nil else { return }
            reachFrame = nil
            place.left = 0
            place.top = 0
            return resize(to: rest)
        }
        reachFrame = rest
        let content = NSRect(x: rest.minX + rect.minX, y: rest.maxY - rect.maxY, width: rect.width, height: rect.height)
        let next = rest.union(content)
        place.left = rest.minX - next.minX
        place.top = next.maxY - rest.maxY
        resize(to: next)
    }

    func layOut() {
        let rest = restFrame ?? reachFrame ?? frame
        reachFrame = nil
        let width = SpotTokens.windowWidth
        let next = NSRect(x: rest.midX - width / 2, y: rest.maxY - SpotTokens.windowHeight, width: width, height: SpotTokens.windowHeight)
        if restFrame == nil {
            place.left = 0
            place.top = 0
            resize(to: next)
        } else {
            restFrame = next
            cover()
        }
        if let reached { reach(reached) }
        takeBackdrop()
    }

    func arrange(_ isOn: Bool) {
        if isOn {
            guard restFrame == nil else { return }
            let rest = reachFrame ?? frame
            let origin = ScreenPlace(screens: ScreenPlace.Screen.all).origin(of: rest.size, window: rest, pointer: NSEvent.mouseLocation)
            restFrame = NSRect(origin: origin ?? rest.origin, size: rest.size)
            reachFrame = nil
            cover()
        } else if let rest = restFrame {
            let home = place.home
            restFrame = nil
            place.left = 0
            place.top = 0
            place.screen = nil
            place.home = .zero
            desktopRead?.cancel()
            desktopRead = nil
            place.glimpse = nil
            place.desktop = nil
            resize(to: rest.offsetBy(dx: home.width, dy: -home.height))
        }
    }

    private func cover() {
        guard let rest = restFrame else { return }
        let middle = NSPoint(x: rest.midX, y: rest.midY)
        guard let shown = NSScreen.screens.first(where: { $0.frame.contains(middle) }) ?? screen ?? NSScreen.main else { return }
        let area = shown.visibleFrame
        readDesktop(of: shown, in: area)
        place.left = rest.minX - area.minX
        place.top = area.maxY - rest.maxY
        place.screen = area.size
        let home = ScreenPlace(screens: ScreenPlace.Screen.all).origin(of: rest.size, keptTop: keptTop, window: rest, pointer: NSEvent.mouseLocation) ?? rest.origin
        place.home = CGSize(width: home.x - rest.minX, height: rest.minY - home.y)
        model?.shelf.place(screen: area.size, windowOrigin: CGPoint(x: place.left, y: place.top))
        resize(to: area)
    }

    func hide(then done: (() -> Void)? = nil) {
        endDrag()
        model?.panelWillHide()
        DispatchQueue.main.asyncAfter(deadline: .now() + MotionTokens.fadeOut) {
            defer { done?() }
            guard self.model?.isShown == false else { return }
            self.orderOut(nil)
            self.screenBackdrop?.orderOut(nil)
            self.pointer.stop()
            self.alphaValue = 1
            self.ignoresMouseEvents = false
            self.model?.panelDidHide()
        }
    }

    override func sendEvent(_ event: NSEvent) {
        switch event.type {
        case .flagsChanged: takeFlags(event)
        case .pressure: takePressure(event)
        case .keyDown: if takeKey(event) { return }
        case .keyUp: model?.releaseKey()
        case .scrollWheel: if takePeekScroll(event) || takeSwipe(event) { return }
        case .rightMouseDown: if takeRightClick(event) { return }
        case .leftMouseDown: if takeFieldPress(event) { return }
        case .leftMouseDragged: if takeDragMove() { return }
        case .leftMouseUp: if endDrag() { return }
        default: break
        }
        if isForceDragging, takeForceDrag(event) { return }
        super.sendEvent(event)
    }

    override func setFrame(_ frameRect: NSRect, display flag: Bool) {
        isPlacing = true
        super.setFrame(frameRect, display: flag)
        isPlacing = false
        placedOrigin = frame.origin
    }

    override func setFrameOrigin(_ point: NSPoint) {
        isPlacing = true
        super.setFrameOrigin(point)
        isPlacing = false
        placedOrigin = frame.origin
    }

    private func takeMove() {
        guard !isPlacing, frame.origin != placedOrigin else { return }
        let delta = CGSize(width: frame.minX - placedOrigin.x, height: frame.minY - placedOrigin.y)
        placedOrigin = frame.origin
        guard restFrame == nil else { return }
        reachFrame?.origin.x += delta.width
        reachFrame?.origin.y += delta.height
        let rest = reachFrame ?? frame
        keep(CGPoint(x: rest.midX, y: rest.maxY))
    }

    private func keep(_ top: CGPoint?) {
        keptTop = top
        if let top {
            model?.files.defaults.set([top.x, top.y], forKey: Self.keptKey)
        } else {
            model?.files.defaults.removeObject(forKey: Self.keptKey)
        }
    }

    func resetPlace() {
        keep(nil)
        guard restFrame == nil else { return }
        let rest = reachFrame ?? frame
        guard let origin = ScreenPlace(screens: ScreenPlace.Screen.all).origin(of: rest.size, window: rest, pointer: NSEvent.mouseLocation) else { return }
        moveRest(to: origin)
    }

    private func moveRest(to origin: CGPoint) {
        let rest = reachFrame ?? frame
        guard origin != rest.origin else { return }
        reachFrame?.origin = origin
        setFrameOrigin(NSPoint(x: frame.minX + origin.x - rest.minX, y: frame.minY + origin.y - rest.minY))
    }

    func takeDrag() {
        guard drag == nil, restFrame == nil, model?.isShown == true else { return }
        let rest = reachFrame ?? frame
        let field = SpotTokens.fieldRect(room: 0)
        drag = WindowDrag(screens: ScreenPlace.Screen.all, frame: rest, anchor: CGPoint(x: field.midX, y: rest.height - field.midY), pointer: NSEvent.mouseLocation)
        if guides == nil { guides = SpotScreenGuides.make() }
    }

    private func takeDragMove() -> Bool {
        let pointer = NSEvent.mouseLocation
        if drag == nil, let press = dragPress {
            guard hypot(pointer.x - press.x, pointer.y - press.y) >= SpotTokens.windowDragStart else { return true }
            takeDrag()
        }
        guard var moved = drag else { return false }
        let origin = moved.move(to: pointer)
        drag = moved
        moveRest(to: origin)
        let rest = reachFrame ?? frame
        keptTop = CGPoint(x: rest.midX, y: rest.maxY)
        guides?.show(moved.guides, below: self)
        return true
    }

    @discardableResult
    private func endDrag() -> Bool {
        let wasPressed = dragPress != nil
        dragPress = nil
        guard drag != nil else { return wasPressed }
        drag = nil
        guides?.hide()
        keep(keptTop)
        return wasPressed
    }

    private static let keptKey = "panelTop"

    private func takeFlags(_ event: NSEvent) {
        model?.hold(event.keyModifiers)
        if let modifier = tap.take(event.keyModifiers, at: event.timestamp), model?.recording != nil {
            model?.recordTap(modifier)
        }
    }

    private func takeKey(_ event: NSEvent) -> Bool {
        tap.spoil()
        guard let model else { return false }
        if event.modifierFlags.intersection(.deviceIndependentFlagsMask) == [.control, .option, .command], event.charactersIgnoringModifiers == "m" {
            model.toggleSlowMotion()
            return true
        }
        let key = event.actionKey
        if model.recording != nil {
            if event.isARepeat { return true }
            if let key, model.handleKey(key) { return true }
            model.record(code: UInt32(event.keyCode), modifiers: event.keyModifiers)
            return true
        }
        if let key, textKeeps(key) { return false }
        if let key, model.handleKey(key) { return true }
        return model.takesEveryKey
    }

    private func takeRightClick(_ event: NSEvent) -> Bool {
        guard let model, model.isShown, !model.isArranging else { return false }
        openMenu(at: event)
        return model.openSheetID == nil || model.menu != nil
    }

    private func takeFieldPress(_ event: NSEvent) -> Bool {
        guard let model, model.isShown, !model.isArranging, model.openSheetID == nil, model.query.isEmpty,
              SpotTokens.fieldRect(room: 0).contains(windowPoint(of: event)),
              let view = contentView?.hitTest(event.locationInWindow),
              view is NSText || view is NSTextField
        else { return false }
        dragPress = NSEvent.mouseLocation
        return true
    }

    private func takeForceDrag(_ event: NSEvent) -> Bool {
        guard let model else { return false }
        switch event.type {
        case .leftMouseDragged:
            model.dragMenu(to: windowPoint(of: event))
        case .leftMouseUp:
            isForceDragging = false
            super.sendEvent(event)
            model.releaseMenu(at: windowPoint(of: event))
            return true
        default: break
        }
        return false
    }

    private func takePressure(_ event: NSEvent) {
        defer { pressStage = event.stage }
        guard event.stage == 2, pressStage < 2 else { return }
        openMenu(at: event)
        isForceDragging = model?.menu != nil
    }

    private func openMenu(at event: NSEvent) {
        model?.openMenu(at: windowPoint(of: event))
    }

    private func windowPoint(of event: NSEvent) -> CGPoint {
        CGPoint(x: event.locationInWindow.x - place.left, y: (contentView?.bounds.height ?? 0) - event.locationInWindow.y - place.top)
    }

    private func takePeekScroll(_ event: NSEvent) -> Bool {
        guard let model, model.peekPane.peek != nil, let rect = model.peekPane.rect, let view = contentView else { return false }
        let point = view.convert(event.locationInWindow, from: nil)
        let top = view.isFlipped ? point.y : view.bounds.height - point.y
        guard rect.contains(CGPoint(x: point.x, y: top)) else { return false }
        model.scrollPeek(by: -event.scrollingDeltaY)
        return true
    }

    private func takeSwipe(_ event: NSEvent) -> Bool {
        guard NSEvent.isSwipeTrackingFromScrollEventsEnabled, let model, model.openSheetID != nil, event.momentumPhase.isEmpty else { return false }
        let phase: FlowSwipe.Phase
        if event.phase.contains(.began) {
            phase = .began
        } else if event.phase.contains(.changed) {
            phase = .changed
        } else if event.phase.contains(.ended) || event.phase.contains(.cancelled) {
            phase = .ended
        } else {
            return false
        }
        let dx = Double(event.scrollingDeltaX) * (event.isDirectionInvertedFromDevice ? 1 : -1)
        switch swipe.take(dx: dx, dy: Double(event.scrollingDeltaY), phase: phase) {
        case .back: return model.back()
        case .forward: return model.forward()
        case nil: return false
        }
    }

    override func becomeKey() {
        super.becomeKey()
        pressWatch?.cancel()
    }

    override func resignKey() {
        super.resignKey()
        pressWatch?.cancel()
        guard model?.isShown == true, model?.holdsFocus != true else { return }
        let loss = FocusLoss(dragCount: NSPasteboard(name: .drag).changeCount)
        guard !take(step(of: loss)) else { return }
        pressWatch = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: SpotsModel.dragWatchPause)
                guard !Task.isCancelled, let self, self.model?.isShown == true else { return }
                if self.take(self.step(of: loss)) { return }
            }
        }
    }

    private func step(of loss: FocusLoss) -> FocusLoss.Step {
        let drag = NSPasteboard(name: .drag)
        return loss.step(isPressed: NSEvent.pressedMouseButtons != 0, dragCount: drag.changeCount, holdsFiles: !SpotPanelDrop.paths(on: drag).isEmpty)
    }

    private func take(_ step: FocusLoss.Step) -> Bool {
        switch step {
        case .wait: return false
        case .close: hide()
        case .followDrag: model?.prepareForDrag()
        }
        return true
    }

    private static let inputSourceChange = Notification.Name("com.apple.Carbon.TISNotifySelectedKeyboardInputSourceChanged")

    private func watchFrontApp(model: SpotsModel) {
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak model] note in
            guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                  app.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return }
            MainActor.assumeIsolated {
                guard let model else { return }
                model.frontAppChanged(to: app.bundleIdentifier)
                guard model.recording != nil, let name = app.localizedName else { return }
                model.appCameToFront(name)
            }
        }
        model.frontAppChanged(to: NSWorkspace.shared.frontmostApplication?.bundleIdentifier)
    }

    private func watchInputSource(model: SpotsModel) {
        DistributedNotificationCenter.default().addObserver(forName: Self.inputSourceChange, object: nil, queue: .main) { [weak model] _ in
            MainActor.assumeIsolated {
                guard let model, model.recording != nil else { return }
                model.inputSourceChanged()
            }
        }
    }

    private static let plainCursors: Void = {
        typealias Draw = @convention(c) (NSView, Selector) -> Void
        let selector = #selector(NSView.updateLayer)
        guard let method = class_getInstanceMethod(NSTextInsertionIndicator.self, selector) else { return }
        let original = unsafeBitCast(method_getImplementation(method), to: Draw.self)
        let plain: @convention(block) (NSTextInsertionIndicator) -> Void = { cursor in
            original(cursor, selector)
            cursor.automaticModeOptions = []
            for layer in cursor.layer?.sublayers ?? [] where layer.sublayers?.contains(where: { $0.filters?.isEmpty == false }) == true {
                layer.removeFromSuperlayer()
            }
        }
        method_setImplementation(method, imp_implementationWithBlock(plain))
    }()

    static func make(model: SpotsModel) -> SpotsPanel {
        _ = plainCursors
        let panel = SpotsPanel(
            contentRect: NSRect(x: 0, y: 0, width: SpotTokens.windowWidth, height: SpotTokens.windowHeight),
            styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        panel.model = model
        if let kept = model.files.defaults.array(forKey: keptKey) as? [CGFloat], kept.count == 2 {
            panel.keptTop = CGPoint(x: kept[0], y: kept[1])
        }
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.level = .floating
        panel.isReleasedWhenClosed = false
        panel.isMovableByWindowBackground = false
        let hosting = NSHostingView(rootView: SpotsWindowView(model: model, place: panel.place))
        hosting.sizingOptions = []
        panel.contentView = hosting
        panel.watchFrontApp(model: model)
        panel.watchInputSource(model: model)
        panel.center()
        panel.takeBackdrop()
        NotificationCenter.default.addObserver(forName: NSWindow.didMoveNotification, object: panel, queue: .main) { [weak panel] _ in
            MainActor.assumeIsolated { panel?.takeMove() }
        }
        return panel
    }
}
