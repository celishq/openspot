import Foundation

enum AlertCall: NounCall {
    case raise(PanelAlert.Source, id: String?, timeout: String?)
    case remove(String)

    private static let form = "[--detail <words>] [--icon <icon>] [--approve <words>] [--reject <words>] [--form <blocks>] [--view <blocks>] [--id <id>] [--timeout <time>] [--from <name>] [--title <words>] [<title>]"

    static let noun = CommandNoun("raise", verbs: [
        CommandVerb("--remove", "<id>", rule: CallRule(flags: .needsApp)) { $0.one.map(Self.remove) },
        CommandVerb("", form, rule: CallRule(inShow: .waits, flags: .needsApp)) { words in
            guard let fit = words.fit, fit.rest.count <= 1, fit.rest.isEmpty || !fit.has("--title") else { return nil }
            return Self.raise(PanelAlert.Source(
                title: fit.value("--title") ?? fit.rest.first, detail: fit.value("--detail"), icon: fit.value("--icon"), approve: fit.value("--approve"),
                reject: fit.value("--reject"), form: fit.value("--form"), view: fit.value("--view"), sender: fit.value("--from")
            ), id: fit.value("--id"), timeout: fit.value("--timeout"))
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
        case .raise(var source, let id, let timeout):
            source.sender = caller?.name ?? source.sender
            source.key = id.map { PanelAlert.Key(spot: caller?.id, id: $0) }
            source.icon = source.icon.map { Self.icon($0, of: caller) }
            return { [source] in
                var source = source
                if let id = caller?.id, let values = await runs.byID[id]?.fieldValues { source = source.hiding(values) }
                return await Self.raise(source, timeout: timeout, at: runs.clock.now(), in: app)
            }
        }
    }

    private static func icon(_ text: String, of caller: Spot?) -> String {
        guard let caller, let icon = Icon(text: text)?.placed(beside: caller.url) else { return text }
        return icon.image ?? icon.file ?? text
    }

    private static func raise(_ source: PanelAlert.Source, timeout: String?, at now: Date, in app: any RunningApp) async -> CommandAnswer {
        let alert: PanelAlert
        do {
            var source = source
            source.lasts = try Timeout.seconds(timeout)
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
