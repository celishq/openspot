import AppKit
import LocalAuthentication
import OpenspotCore
import SwiftUI

extension OpenspotApp: SpotsHost {
    func dismiss() {
        panel?.hide()
        guard NSApp.isActive else { return }
        if SpotFrontApp.returnsToOwn, let window = NSApp.orderedWindows.first(where: { $0.isVisible && $0.canBecomeKey && !($0 is SpotsPanel) }) {
            window.makeKeyAndOrderFront(nil)
        } else {
            SpotFrontApp.previous?.activate()
        }
    }

    func show() {
        if !model.isShown || model.isWarming { showWindow() }
    }

    func open(_ url: URL) {
        NSWorkspace.shared.open(url)
    }

    func applyConfig(_ config: Config) {
        keys.apply(config)
    }

    func paint(_ colours: Theme.Colours) {
        SpotLoadedTheme.shared.paint(colours)
    }

    func layOut(_ layout: Theme.Layout) {
        SpotLoadedTheme.shared.lay(layout)
        panel?.layOut()
    }

    func arrange(_ isOn: Bool) {
        panel?.arrange(isOn)
    }

    func resetPlace() {
        panel?.resetPlace()
    }

    func widen() {
        SpotLoadedTheme.shared.widen()
        panel?.layOut()
    }

    func setEntryKey(on isOn: Bool) {
        keys.setEntry(on: isOn)
    }

    func hold(_ keys: [GlobalKey]) {
        self.keys.hold(keys)
    }

    func float(_ entry: SpotsModel.Entry, followsDrag: Bool) {
        windows.float(entry, followsDrag: followsDrag)
    }

    func hang(_ entry: SpotsModel.Entry) {
        windows.float(entry, followsDrag: false, under: menuBar?.frame(of: entry.id))
    }

    func land(_ id: String) {
        windows.land(id)
    }

    func window(_ entry: SpotsModel.Entry) {
        if model.isShown { panel?.hide() }
        recordFront()
        windows.window(entry)
    }

    func focusWindow(_ id: String) {
        windows.focus(id)
    }

    func alert(_ ask: AccessAlert) {
        windows.alert(ask)
    }

    func showSettings() {
        if model.isShown { panel?.hide() }
        recordFront()
        windows.openSettings()
    }

    func takesDrop(at point: NSPoint) -> Bool {
        liesOnPanelDrop(point) || windows.floatTakesDrop(at: point)
    }

    var isPointerOverDrop: Bool {
        liesOnPanelDrop(NSEvent.mouseLocation)
    }

    var isPointerOverWindow: Bool {
        windows.isPointerOverWindow
    }

    private func liesOnPanelDrop(_ point: NSPoint) -> Bool {
        panel?.showsDrop(at: point) == true || item?.contains(point) == true
    }

    var draggedPaths: [String] {
        SpotPanelDrop.paths
    }

    var isMouseDown: Bool {
        NSEvent.pressedMouseButtons & 1 != 0
    }

    var pastedPaths: [String] {
        SpotPanelDrop.paths(on: .general)
    }

    var frontApp: FrontApp? {
        SpotFrontApp.outside.flatMap(FrontApp.init)
    }

    func takeFocus() {
        panel?.makeKey()
    }

    func openStore(file: URL) {
        Task { _ = await StoreWindow.show(model: model, source: file.path) }
    }

    func allows(_ reason: String) async -> Bool {
        if Self.unlocks.covers(reason, at: Date()) { return true }
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            model.toast(.failure("Openspot cannot guard your account key on this Mac. Set a login password or Touch ID in System Settings, then try again."))
            return false
        }
        let passed = (try? await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)) == true
        await SpotTouchIDPrompt.waitUntilGone()
        guard passed else { return false }
        Self.unlocks.pass(reason, at: Date())
        return true
    }

    func copy(_ file: URL) {
        SpotClipboard.write([file as NSURL])
    }

    func prepare(_ items: [SpotItem], glyphs: [String]) async {
        if !glyphs.isEmpty { SpotItemIcon.bind(glyphs: glyphs) }
        await SpotIconStore.shared.prepare(items)
    }

    func prepareCards(glyphs: [String]) {
        SpotItemIcon.prepare(glyphs: glyphs, size: SpotTokens.glyph)
    }

    func nextFrame(_ body: @escaping @MainActor () -> Void) {
        frame.run(in: panel?.contentView, body)
    }

    func change(_ motion: PanelMotion?, _ body: () -> Void, completion: @escaping @MainActor () -> Void) {
        var transaction = Transaction(animation: motion.map(SpotMotion.animation))
        transaction.disablesAnimations = motion == nil
        transaction.addAnimationCompletion(criteria: .logicallyComplete) { MainActor.assumeIsolated { completion() } }
        lastChange = transaction
        withTransaction(transaction, body)
    }

    func snap(_ body: () -> Void) {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        lastChange = transaction
        withTransaction(transaction, body)
    }

    func join(_ body: () -> Void) {
        withTransaction(lastChange, body)
    }

    func change(_ motion: PanelMotion?, _ body: () -> Void, completion: @escaping @MainActor () -> Void, removal: @escaping @MainActor () -> Void) {
        var transaction = Transaction(animation: motion.map(SpotMotion.animation))
        transaction.disablesAnimations = motion == nil
        transaction.addAnimationCompletion(criteria: .logicallyComplete) { MainActor.assumeIsolated { completion() } }
        transaction.addAnimationCompletion(criteria: .removed) { MainActor.assumeIsolated { removal() } }
        lastChange = transaction
        withTransaction(transaction, body)
    }
}
