enum ActionCall: NounCall {
    case add(KeptAction)
    case remove(spot: String, id: String)
    case list(spot: String)
    case restore(KeptActions)

    static let noun = CommandNoun("action", verbs: [
        CommandVerb("add", "<id> [--title <words>] [--icon <icon>] [--value <text>] [--spot <spot>]") { words in
            of(words) { spot, fit in fit.rest.first.map { Self.add(KeptAction(spot: spot, id: $0, title: fit.value("--title"), icon: fit.value("--icon"), value: fit.value("--value"))) } }
        },
        CommandVerb("remove", "<id> [--spot <spot>]") { words in
            of(words) { spot, fit in fit.rest.first.map { Self.remove(spot: spot, id: $0) } }
        },
        CommandVerb("list", "[--spot <spot>]") { words in
            of(words) { spot, fit in fit.rest.isEmpty ? Self.list(spot: spot) : nil }
        }
    ])

    private static func of(_ words: CallWords, _ call: (String, CommandForm.Words) -> Self?) -> (any NounCall)? {
        guard let fit = words.fit, fit.rest.count < 2 else { return nil }
        guard let spot = fit.value(CallWords.spotWord) ?? words.spot else {
            return CallFault.refused("`openspot action` needs a spot. Run it from a spot, or name one with `--spot <id>`.")
        }
        return call(spot, fit)
    }

    var spot: String {
        switch self {
        case .add(let action): action.spot
        case .remove(let spot, _), .list(let spot): spot
        case .restore(let before): before.spot
        }
    }

    var reached: ReachedSpots {
        .one(spot)
    }

    func rule(_ rule: CallRule, spot caller: String?) -> CallRule {
        guard caller.map({ SpotID(spot).isSameFolder(as: SpotID($0)) }) != true else { return rule }
        if case .list = self { return CallRule(use: .spots, used: "read the actions of another spot") }
        return CallRule(use: .spots, used: "changed an action of another spot")
    }
}
