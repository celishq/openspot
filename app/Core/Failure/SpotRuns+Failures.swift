import Foundation

extension SpotRuns {
    func keep(failure text: String, _ record: CallLog.Record, of spot: Spot) {
        let draft = Timeline.Draft(kind: .text, values: [record.text(within: Timeline.heldText)], title: "\(spot.name) failed", icon: "exclamationmark.triangle.fill", detail: text, key: "failure \(record.arguments.joined(separator: " "))", tags: [Timeline.failureTag])
        timeline.add(draft, of: spot.id, at: now()) { [weak self] _ in
            Task { @MainActor in self?.timelineChanged(spot.id, by: nil) }
        }
    }
}
