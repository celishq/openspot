import AppKit
import Observation
import OpenspotCore

@MainActor
final class FloatWindows {
    private let model: SpotsModel
    private var floats: [String: SpotFloatPanel] = [:]

    init(model: SpotsModel) {
        self.model = model
    }

    func float(_ entry: SpotsModel.Entry, followsDrag: Bool, under item: NSRect? = nil) {
        let pointer = NSEvent.mouseLocation
        let anchor = item.map(FloatAnchor.menuItem) ?? (entry.spot.floatsAtTextCursor && !followsDrag ? TextCursor.rect().map(FloatAnchor.caret) : nil)
        if let shown = floats[entry.id] {
            shown.anchor = anchor
            shown.show(at: pointer, isDragging: followsDrag)
            return
        }
        let window = SpotFloatPanel.make(model: model, id: entry.id, at: anchor)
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

    func land(_ id: String) {
        floats.removeValue(forKey: id)?.orderOut(nil)
    }

    func takesDrop(at point: NSPoint) -> Bool {
        floats.values.contains { $0.isVisible && $0.frame.contains(point) }
    }
}
