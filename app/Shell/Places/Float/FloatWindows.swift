import AppKit
import Observation
import OpenspotCore

@MainActor
final class FloatWindows {
    private let model: SpotsModel
    private var floats: [String: any FloatFrame] = [:]

    init(model: SpotsModel) {
        self.model = model
    }

    func float(_ entry: SpotsModel.Entry, followsDrag: Bool, under item: NSRect? = nil) {
        let pointer = NSEvent.mouseLocation
        let anchor = item.map(FloatAnchor.menuItem) ?? (entry.spot.floatsAtTextCursor && !followsDrag ? TextCursor.rect().map(FloatAnchor.caret) : nil)
        if let shown = floats[entry.id] {
            (shown as? SpotFloatPanel)?.anchor = anchor
            shown.show(at: pointer, isDragging: followsDrag)
            return
        }
        let window = make(entry.id, at: anchor, followsDrag: followsDrag)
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

    func land(_ id: String) {
        floats.removeValue(forKey: id)?.end()
    }

    private func make(_ id: String, at anchor: FloatAnchor?, followsDrag: Bool) -> any FloatFrame {
        guard model.floatsInWindow(id, followsDrag: followsDrag) else { return SpotFloatPanel.make(model: model, id: id, at: anchor) }
        let window = FloatWindow(model: model, id: id)
        window.closed = { [model] in
            if model.runs.floating.contains(id) { model.land(id) }
        }
        return window
    }

    func takesDrop(at point: NSPoint) -> Bool {
        floats.values.contains { $0.isVisible && $0.frame.contains(point) }
    }
}
