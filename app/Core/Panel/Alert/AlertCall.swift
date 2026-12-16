import Foundation

enum AlertCall: NounCall {
    case raise(sender: String?, timeout: String?)

    static let noun = CommandNoun("raise", verbs: [
        CommandVerb("", "[--timeout <time>] [--from <name>]", rule: CallRule(inShow: .waits, flags: .needsApp)) { words in
            guard let fit = words.fit, fit.rest.isEmpty else { return nil }
            return Self.raise(sender: fit.value("--from"), timeout: fit.value("--timeout"))
        }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        guard case .raise(let sender, let timeout) = self else { return nil }
        guard let app = context.app, let runs = context.runs else { return CommandAnswer.notRunning("raise") }
        let caller = context.caller?.name
        let stdin = context.stdin
        return {
            let alert: PanelAlert
            do {
                alert = try PanelAlert(frame: await stdin.text(), sender: caller ?? sender, time: timeout, at: await runs.clock.now())
            } catch {
                return CommandAnswer(errors: "\((error as? SpotError)?.reason ?? error.localizedDescription)\n", code: 2)
            }
            switch await app.answer(to: alert) {
            case .answered(let answer): return CommandAnswer(output: answer)
            case .shown: return CommandAnswer(output: "")
            case .closed: return CommandAnswer(errors: "The person closed the alert without an answer.\n", code: 4)
            case .expired: return CommandAnswer(errors: "No answer came in \(alert.time).\n", code: 5)
            case .stopped: return CommandAnswer(errors: "The alert stopped before an answer came.\n", code: 1)
            case .full: return CommandAnswer(errors: "\(AlertStack.limit) alerts already wait on the panel. Try again when one has left.\n", code: 1)
            }
        }
    }
}
