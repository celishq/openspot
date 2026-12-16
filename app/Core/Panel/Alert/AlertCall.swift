import Foundation

enum AlertCall: NounCall {
    case raise(PanelAlert.Source)
    case remove(String)

    static let noun = CommandNoun("raise", verbs: [
        CommandVerb("--remove", "<id>", rule: CallRule(flags: .needsApp)) { $0.one.map(Self.remove) },
        CommandVerb(
            "", "[--approve <words>] [--reject <words>] [--form <blocks>] [--from <name>] \(Notice.form) [<title>]", rule: CallRule(inShow: .waits, flags: .needsApp)
        ) { words in
            guard let fit = words.fit, fit.rest.count <= 1, let notice = Notice(fit) else { return nil }
            return Self.raise(PanelAlert.Source(notice: notice, approve: fit.value("--approve"), reject: fit.value("--reject"), form: fit.value("--form"), sender: fit.value("--from")))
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
        case .raise(let given):
            return {
                var source = given
                source.spot = caller
                if let id = caller?.id, let values = await runs.byID[id]?.fieldValues { source = source.hiding(values) }
                return await Self.raise(source, at: runs.clock.now(), in: app)
            }
        }
    }

    private static func raise(_ source: PanelAlert.Source, at now: Date, in app: any RunningApp) async -> CommandAnswer {
        let alert: PanelAlert
        do { alert = try PanelAlert(source, at: now) } catch { return CommandAnswer(failure: error, code: 2) }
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
