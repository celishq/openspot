import AppKit
import ObjectiveC
import OpenspotCore
import SwiftUI

final class SpotsPanel: NSPanel {
    private(set) var model: SpotsModel?
    let place = SpotsWindowPlace()
    private var pressWatch: Task<Void, Never>?
    var tap = ModifierTap()
    var swipe = FlowSwipe()
    var pressStage = 0
    var isForceDragging = false
    private var screenBackdrop: SpotScreenBackdrop?
    var panelFrame = PanelFrame()
    private var desktopRead: Task<Void, Never>?
    private var isPlacing = false
    private var isDocked = false
    var drag: WindowDrag?
    var dragPress: NSPoint?
    var guides: SpotScreenGuides?
    private lazy var pointer = ToastPointer(area: { [weak self] in self?.clickFrame ?? .infinite }) { [weak self] inside in
        self?.ignoresMouseEvents = !inside
    }

    var contentFrame: NSRect {
        panelFrame.contentFrame(in: frame, offset: CGPoint(x: place.left, y: place.top), size: CGSize(width: SpotTokens.windowWidth, height: SpotTokens.windowHeight))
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
        apply(panelFrame.unreach(frame: frame))
        apply(panelFrame.place(window: window, frame: frame, screens: screens, fallback: fallbackScreen, pointer: NSEvent.mouseLocation))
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
            let soft = Task { @MainActor in await DesktopPicture.soft(for: screen, in: area) }
            if let glimpse = await DesktopPicture.glimpse(for: screen, in: area) { self?.show(glimpse, as: \.glimpse) }
            if let picture = await soft.value { self?.show(picture, as: \.soft) }
            if let picture = await sharp.value { self?.show(picture, as: \.desktop) }
        }
    }

    private func show(_ picture: DesktopPicture, as part: ReferenceWritableKeyPath<SpotsWindowPlace, DesktopPicture?>) {
        guard !Task.isCancelled, panelFrame.isCovering else { return }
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
        panelFrame.hasRoomRight(of: sheet, for: width, frame: frame, area: screen?.visibleFrame)
    }

    func reach(_ rect: CGRect?) {
        apply(panelFrame.reach(rect, frame: frame))
    }

    func layOut() {
        let size = CGSize(width: SpotTokens.windowWidth, height: SpotTokens.windowHeight)
        apply(panelFrame.layOut(size: size, frame: frame, screens: ScreenPlace.Screen.all, fallback: fallbackScreen, pointer: NSEvent.mouseLocation))
        apply(panelFrame.reachAgain(in: frame))
        takeBackdrop()
    }

    func stepAside(_ isAside: Bool) {
        guard isAside else {
            NSApp.activate()
            orderFrontRegardless()
            makeKey()
            return
        }
        orderOut(nil)
    }

    func dock(_ isDocked: Bool) {
        self.isDocked = isDocked
        guard isDocked else {
            NSApp.activate()
            guard model?.isShown == true, model?.isWarming != true else { return show() }
            orderFrontRegardless()
            screenBackdrop?.show(on: screen, below: self)
            makeKey()
            return
        }
        orderOut(nil)
        screenBackdrop?.orderOut(nil)
    }

    func arrange(_ isOn: Bool) {
        if isOn {
            apply(panelFrame.arrange(frame: frame, screens: ScreenPlace.Screen.all, fallback: fallbackScreen, pointer: NSEvent.mouseLocation))
        } else {
            apply(panelFrame.endArranging(home: place.home))
        }
    }

    private var fallbackScreen: ScreenPlace.Screen? {
        (screen ?? NSScreen.main).map { ScreenPlace.Screen(frame: $0.frame, area: $0.visibleFrame) }
    }

    func apply(_ change: PanelFrame.Change?) {
        guard let change else { return }
        if let cover = change.cover, let shown = NSScreen.screens.first(where: { $0.frame == cover.screen.frame }) ?? screen ?? NSScreen.main {
            readDesktop(of: shown, in: cover.screen.area)
        }
        if let offset = change.offset {
            place.left = offset.x
            place.top = offset.y
        }
        if let cover = change.cover {
            place.screen = cover.screen.area.size
            place.home = cover.home
        }
        if change.isUncovered {
            place.screen = nil
            place.home = .zero
            desktopRead?.cancel()
            desktopRead = nil
            place.glimpse = nil
            place.desktop = nil
            place.soft = nil
        }
        if let frame = change.frame { resize(to: frame) }
        if let origin = change.origin { setFrameOrigin(origin) }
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

    override func setFrame(_ frameRect: NSRect, display flag: Bool) {
        isPlacing = true
        super.setFrame(frameRect, display: flag)
        isPlacing = false
        panelFrame.placed(at: frame.origin)
    }

    override func setFrameOrigin(_ point: NSPoint) {
        isPlacing = true
        super.setFrameOrigin(point)
        isPlacing = false
        panelFrame.placed(at: frame.origin)
    }

    private func takeMove() {
        guard !isPlacing, panelFrame.move(to: frame.origin) else { return }
        keep(panelFrame.top(in: frame))
    }

    func keep(_ top: CGPoint?) {
        panelFrame.keptTop = top
        if let top {
            model?.files.defaults.set([top.x, top.y], forKey: Self.keptKey)
        } else {
            model?.files.defaults.removeObject(forKey: Self.keptKey)
        }
    }

    func resetPlace() {
        keep(nil)
        apply(panelFrame.resetPlace(frame: frame, screens: ScreenPlace.Screen.all, pointer: NSEvent.mouseLocation))
    }

    private static let keptKey = "panelTop"

    override func becomeKey() {
        super.becomeKey()
        pressWatch?.cancel()
    }

    override func resignKey() {
        super.resignKey()
        pressWatch?.cancel()
        guard model?.isShown == true, model?.holdsFocus != true, !isDocked else { return }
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
        NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak model] _ in
            MainActor.assumeIsolated { model?.comeBack() }
        }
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
            panel.panelFrame.keptTop = CGPoint(x: kept[0], y: kept[1])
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
