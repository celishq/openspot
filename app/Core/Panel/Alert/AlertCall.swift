import Foundation

enum AlertCall: NounCall {
    case show(PanelAlert.Source)
    case remove(String)
    case list(PrintForm)
    case answer(String, button: String, values: [TextBlock.Field])
    case close(String)

    private static let reads = CallRule(use: .app, used: "read your alerts", flags: .needsApp)
    private static let answers = CallRule(use: .app, used: "answered an alert", inShow: .changes("answers an alert"), flags: .needsApp)

    static let noun = CommandNoun("alert", verbs: [
        CommandVerb("--remove", "<id>", rule: CallRule(flags: .needsApp)) { $0.one.map(Self.remove) },
        CommandVerb("list", "[--json]", rule: reads) { words in
            words.fit.flatMap { $0.rest.isEmpty ? Self.list($0.form) : nil }
        },
        CommandVerb("answer", "<id> <button> [<field>=<value>...]", rule: answers) { words in
            guard words.rest.count >= 2 else { return nil }
            do {
                return Self.answer(words.rest[0], button: words.rest[1], values: try Manifest.InputCheck.fields(of: Array(words.rest.dropFirst(2)), as: .value))
            } catch {
                return CallFault.refused(SpotRuns.reason(error))
            }
        },
        CommandVerb("close", "<id>", rule: answers) { $0.one.map(Self.close) },
        CommandVerb(
            "", "[--approve <words>] [--reject <words>] [--form <blocks>] [--from <name>] \(Notice.form) [<title>]", rule: CallRule(inShow: .waits, flags: .needsApp)
        ) { words in
            guard let fit = words.fit, fit.rest.count <= 1, let notice = Notice(fit) else { return nil }
            return Self.show(PanelAlert.Source(notice: notice, approve: fit.value("--approve"), reject: fit.value("--reject"), form: fit.value("--form"), sender: fit.value("--from")))
        }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        guard let app = context.app, let runs = context.runs else { return CommandAnswer.notRunning("alert") }
        let caller = context.caller
        switch self {
        case .list(let form):
            return CommandAnswer.work {
                let now = runs.clock.now()
                return try form.text(of: await app.alerts().map { PendingAlert($0, at: now) })
            }
        case .answer(let id, let button, let values):
            return CommandAnswer.work {
                try await app.answerAlert(PanelAlert.id(of: id), pressing: button, values: Dictionary(values.map { ($0.key, $0.value) }, uniquingKeysWith: { _, last in last }))
                return ""
            }
        case .close(let id):
            return CommandAnswer.work {
                try await app.closeAlert(PanelAlert.id(of: id))
                return ""
            }
        case .remove(let id):
            return {
                await app.removeAlert(PanelAlert.Key(spot: caller?.id, id: id))
                return CommandAnswer(output: "")
            }
        case .show(let given):
            return {
                var source = given
                source.spot = caller
                if let id = caller?.id, let values = await runs.byID[id]?.fieldValues { source = source.hiding(values) }
                return await Self.show(source, at: runs.clock.now(), in: app)
            }
        }
    }

    private static func show(_ source: PanelAlert.Source, at now: Date, in app: any RunningApp) async -> CommandAnswer {
        let alert: PanelAlert
        do { alert = try PanelAlert(source, at: now) } catch { return CommandAnswer(failure: error, code: 2) }
        return switch await app.answer(to: alert) {
        case .answered(let answer): CommandAnswer(output: answer)
        case .shown: CommandAnswer(output: "")
        case .closed: CommandAnswer(errors: "The person closed the alert without an answer.\n", code: 4)
        case .expired: CommandAnswer(errors: "The time ran out before an answer came.\n", code: 5)
        case .stopped: CommandAnswer(errors: "The alert was taken away before an answer came.\n", code: 1)
        case .full: CommandAnswer(errors: "\(AlertQueue.limit) alerts already wait on the panel. Try again when one has left.\n", code: 1)
        }
    }
}
