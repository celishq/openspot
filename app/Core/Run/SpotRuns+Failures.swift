import Foundation

extension SpotRuns {
    func keep(failure text: String, _ record: CallLog.Record, of spot: Spot) {
        var draft = Timeline.Draft(kind: .text, values: [record.text(within: Timeline.heldText)], title: "\(spot.name) failed", icon: "exclamationmark.triangle.fill", detail: text, key: "failure \(record.arguments.joined(separator: " "))")
        draft.tags = [Timeline.failureTag]
        let kept = draft
        let timeline = timeline
        let at = now()
        failureWrites.async { [weak self] in
            guard (try? timeline.add(kept, of: spot.id, at: at)) != nil else { return }
            Task { @MainActor in self?.timelineChanged(spot.id, by: nil) }
        }
    }
}
