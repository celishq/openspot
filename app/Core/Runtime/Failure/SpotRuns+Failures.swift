import Foundation

extension SpotRuns {
    func keep(failure text: String, _ record: CallLog.Record, of spot: Spot) {
        let draft = Timeline.Draft(kind: .text, values: [record.text(within: Timeline.heldText)], title: "\(spot.name) failed", icon: "exclamationmark.triangle.fill", detail: text, key: "failure \(record.arguments.joined(separator: " "))", peek: Self.fixes(of: spot), tags: [Timeline.failureTag])
        timeline.add(draft, of: spot.id, at: clock.now()) { [weak self] _ in
            Task { @MainActor in self?.timelineChanged(spot.id, by: nil) }
        }
    }

    private static func fixes(of spot: Spot) -> [TextBlock] {
        let button = { (id: String, title: String, verb: String) in
            TextBlock(fields: [.init(key: BlockKind.button.word, value: id), .init(key: ViewNode.parentKey, value: "fix"), .init(key: "title", value: title), .init(key: PeekAct.key, value: "spot \(verb) \(spot.id)")])
        }
        return [TextBlock(fields: [.init(key: BlockKind.peek.word, value: "fix"), .init(key: BlockKind.roleKey, value: "peek")]), button("prompt", "Copy prompt for AI", "prompt"), button("edit", "Edit", "edit")]
    }
}
