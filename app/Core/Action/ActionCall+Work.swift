extension ActionCall {
    func work(in context: CallContext) -> CommandAPI.Work? {
        let (places, app, spot) = (context.places, context.app, self.spot)
        return CommandAnswer.work {
            guard let declared = try places.spots.scan().scripts.first(where: { $0.id == spot }) else {
                throw SpotError.failed(1, "Openspot has no spot \(spot). Run `openspot spot list` to see each one.")
            }
            let before = places.config.read()
            let now = declared.taking(actions: before.actions)
            switch self {
            case .list:
                return now.commands.map(\.block).joined(separator: "\n")
            case .add(let action):
                if let refusal = context.caller?.iconRefusal(action.icon) { throw SpotError.failed(1, refusal) }
                try Self.check(action, in: now, kept: before.actions(of: spot).count)
            case .restore:
                break
            case .remove(_, let id):
                guard now.actions.contains(where: { $0.id == id }) else { throw SpotError.failed(1, "\(declared.name) has no action `\(id)`. `openspot action list` prints its actions.") }
            }
            let config = try places.config.change { config in
                switch self {
                case .add(let action): config.add(action)
                case .remove(_, let id): config.remove(action: id, of: spot, isDeclared: declared.actions.contains { $0.id == id })
                case .restore(let before): config.restore(before)
                case .list: break
                }
            }
            if config.config != before { await app?.configChanged(.spots([spot]), to: config) }
            return ""
        }
    }

    private static func check(_ action: KeptAction, in spot: Spot, kept: Int) throws {
        guard Manifest.Setting.isKey(action.id) else { throw SpotError.failed(2, "`\(action.id)` is not an id of an action. Use letters, digits and dashes, such as `left-third`.") }
        guard !spot.actions.contains(where: { $0.id == action.id }) else { return }
        guard action.title?.isEmpty == false else { throw SpotError.failed(2, "A new action needs its words, such as `openspot action add \(action.id) --title \"Left Third\"`.") }
        guard kept < KeptAction.limit else { throw SpotError.failed(1, "\(spot.name) has \(KeptAction.limit) actions, the most that a spot can add. Remove one first.") }
    }
}

private extension Manifest.Action {
    var block: String {
        TextBlock(fields: [TextBlock.Field(key: "item", value: id)] + [("title", title), ("icon", icon), ("value", value)].compactMap { name, value in value.map { .init(key: name, value: $0) } }).text
    }
}
