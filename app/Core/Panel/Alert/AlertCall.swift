import Foundation

enum AlertCall: NounCall {
    case raise(PanelAlert.Source, id: String?)
    case remove(String)

    private static let form = "[--title <words>] [--detail <words>] [--button <id=title>]... [--form <blocks>] [--view <blocks>] [--id <id>] [--timeout <time>] [--from <name>]"

    static let noun = CommandNoun("raise", verbs: [
        CommandVerb("--remove", "<id>", rule: CallRule(flags: .needsApp)) { $0.one.map(Self.remove) },
        CommandVerb("", form, rule: CallRule(inShow: .waits, flags: .needsApp)) { words in
            guard let fit = words.fit, fit.rest.isEmpty else { return nil }
            return Self.raise(PanelAlert.Source(
                title: fit.value("--title"), detail: fit.value("--detail"), buttons: fit.values("--button"), form: fit.value("--form"),
                view: fit.value("--view"), sender: fit.value("--from"), time: fit.value("--timeout")
            ), id: fit.value("--id"))
        }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        guard let app = context.app, let runs = context.runs else { return CommandAnswer.notRunning("raise") }
        let caller = context.caller
        switch self {
        case .remove(let id):
            return {
                await app.removeAlert(PanelAlert.Key(spot: caller?.id, id: id))
                return CommandAnswer(output: "")
            }
        case .raise(var source, let id):
            source.sender = caller?.name ?? source.sender
            source.key = id.map { PanelAlert.Key(spot: caller?.id, id: $0) }
            return { [source] in await Self.raise(source, at: runs.clock.now(), in: app) }
        }
    }

    private static func raise(_ source: PanelAlert.Source, at now: Date, in app: any RunningApp) async -> CommandAnswer {
        let alert: PanelAlert
        do {
            alert = try PanelAlert(source, at: now)
        } catch {
            return CommandAnswer(errors: "\((error as? SpotError)?.reason ?? error.localizedDescription)\n", code: 2)
        }
        return switch await app.answer(to: alert) {
        case .answered(let answer): CommandAnswer(output: answer)
        case .shown: CommandAnswer(output: "")
        case .closed: CommandAnswer(errors: "The person closed the alert without an answer.\n", code: 4)
        case .expired: CommandAnswer(errors: "The time ran out before an answer came.\n", code: 5)
        case .stopped: CommandAnswer(errors: "The alert was taken away before an answer came.\n", code: 1)
        case .full: CommandAnswer(errors: "\(AlertStack.limit) alerts already wait on the panel. Try again when one has left.\n", code: 1)
        }
    }
}
