import AppKit
import OpenspotCore
import SwiftUI

final class FloatWindow: AppWindow, FloatFrame {
    private let model: SpotsModel
    private let id: String

    init(model: SpotsModel, id: String, onMenu: @escaping (CGRect?) -> Void = { _ in }) {
        self.model = model
        self.id = id
        let size = model.floatWindow(of: id)
        weak var shown: FloatWindow?
        super.init(title: model.card(id: id)?.state.title ?? "", name: "float-window", size: size, minSize: .zero, remembers: false, content: SpotFloatView(model: model, id: id, kind: .window, onMenu: onMenu) { shown?.fit($0) })
        shown = self
        titleVisibility = .visible
        let buttons = NSTitlebarAccessoryViewController()
        buttons.layoutAttribute = .trailing
        buttons.view = NSHostingView(rootView: FloatButtons(model: model, id: id))
        buttons.view.frame.size.width = FloatButtons.width
        addTitlebarAccessoryViewController(buttons)
        fit(size)
    }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, let key = event.actionKey, !textKeeps(key), model.handleFloatKey(key, in: id) { return }
        if event.type == .rightMouseDown, model.opensMenu(inFloat: id) { return }
        super.sendEvent(event)
    }

    override func zoom(_ sender: Any?) {
        super.zoom(sender)
        model.resizeFloat(id, to: frame.size)
    }

    func windowDidEndLiveResize(_ notification: Notification) {
        model.resizeFloat(id, to: frame.size)
    }

    func show(at pointer: NSPoint, isDragging: Bool) {
        if !isVisible || isDragging { move(to: .pointer(pointer)) }
        if isDragging { orderFrontRegardless() } else { show() }
    }

    func raise() -> Bool {
        guard isMiniaturized || (isVisible && !isKeyWindow) else { return false }
        if isMiniaturized { deminiaturize(nil) }
        show()
        return true
    }

    func end() {
        close()
    }

    func pin(_ isPinned: Bool) {
        level = isPinned ? .floating : .normal
        collectionBehavior = isPinned ? [.canJoinAllSpaces, .fullScreenAuxiliary] : [.fullScreenNone]
    }

    private func fit(_ size: CGSize) {
        let smallest = model.smallestFloat(of: id)
        minSize = smallest ?? .zero
        if smallest != nil { styleMask.insert(.resizable) } else { styleMask.remove(.resizable) }
        pin(model.isPinned(float: id))
        grow(to: size)
    }
}
