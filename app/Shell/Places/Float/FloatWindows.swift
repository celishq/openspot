import AppKit
import Observation
import OpenspotCore

@MainActor
final class FloatWindows {
    private let model: SpotsModel
    private var floats: [String: any FloatFrame] = [:]
    private(set) var menu: FloatMenuWindow?

    init(model: SpotsModel) {
        self.model = model
    }

    func float(_ entry: SpotsModel.Entry, as kind: FloatKind, followsDrag: Bool, under item: NSRect?) {
        let pointer = NSEvent.mouseLocation
        let anchor = item.map(FloatAnchor.menuItem) ?? (kind == .textCursor ? TextCursor.rect().map(FloatAnchor.caret) : nil)
        if let shown = floats[entry.id] {
            (shown as? FloatPanel)?.anchor = anchor
            shown.show(at: pointer, isDragging: followsDrag)
            return
        }
        let window = make(entry.id, as: kind, at: anchor)
        floats[entry.id] = window
        Task { @MainActor [model] in
            let end = ContinuousClock.now + .seconds(model.runs.opening.answerPause)
            while model.runsByID[entry.id]?.isWaiting == true, ContinuousClock.now < end {
                try? await Task.sleep(for: .milliseconds(10))
            }
            guard floats[entry.id] === window else { return }
            window.contentView?.layoutSubtreeIfNeeded()
            window.show(at: pointer, isDragging: followsDrag)
        }
    }

    func raise(_ id: String) -> Bool {
        (floats[id] as? FloatWindow)?.raise() == true
    }

    func frame(of id: String) -> (any FloatFrame)? {
        floats[id]
    }

    func showMenu(beside row: CGRect?, in id: String) {
        guard let row, let float = floats[id] else { return menu?.hide() ?? () }
        let window = menu ?? FloatMenuWindow.make(model: model)
        menu = window
        window.show(beside: row, over: float, of: id)
    }

    func land(_ id: String) {
        floats.removeValue(forKey: id)?.end()
    }

    private func make(_ id: String, as kind: FloatKind, at anchor: FloatAnchor?) -> any FloatFrame {
        guard kind == .window else { return FloatPanel.make(model: model, id: id, as: kind, at: anchor) { [weak self] in self?.showMenu(beside: $0, in: id) } }
        let window = FloatWindow(model: model, id: id) { [weak self] in self?.showMenu(beside: $0, in: id) }
        window.closed = { [model] in
            if model.runs.floating.contains(id) { model.land(id) }
        }
        return window
    }

    func takesDrop(at point: NSPoint) -> Bool {
        floats.values.contains { $0.isVisible && $0.frame.contains(point) }
    }
}
