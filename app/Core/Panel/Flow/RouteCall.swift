import Foundation

enum RouteCall: NounCall {
    case move(FlowMove, name: String)

    private static let rule = CallRule(inShow: .changes("moves the panel"), flags: [.needsApp, .needsPanel])

    static let noun = CommandNoun("route", verbs: [
        CommandVerb("push", "<route> [--title <words>] [--replace] [--query <text>]", rule: rule) { words in
            guard let fit = words.fit, fit.rest.count == 1 else { return nil }
            return Self.move(.push(spot: nil, route: fit.rest[0], title: fit.value("--title"), replace: fit.has("--replace"), query: fit.value("--query")), name: "route push")
        },
        CommandVerb("back", "[--root]", rule: rule) { words in
            guard let fit = words.fit, fit.rest.isEmpty else { return nil }
            return Self.move(.pop(all: fit.has("--root")), name: "route back")
        },
        CommandVerb("close", "", rule: rule) { words in
            words.none ? Self.move(.close, name: "route close") : nil
        }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        guard case .move(let move, let name) = self else { return nil }
        return SpotEffect.route(move).work(in: context, name: name)
    }
}
