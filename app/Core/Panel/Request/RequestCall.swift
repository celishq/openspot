import Foundation

enum RequestCall: NounCall {
    case raise(sender: String?, timeout: String?)

    private static let standardTimeout = "1h"
    private static let longestTimeout: TimeInterval = 86_400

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
        let words = timeout ?? Self.standardTimeout
        return {
            guard let lasts = Manifest.Triggers.age(words), lasts <= Self.longestTimeout else {
                return CommandAnswer(errors: "`--timeout` takes a time of up to 24 hours, such as `90s`, `10m` or `2h`: \(words)\n", code: 2)
            }
            let request: PanelRequest
            do {
                request = try PanelRequest(frame: await stdin.text(), sender: caller ?? sender, lasts: lasts, at: await runs.clock.now())
            } catch {
                return CommandAnswer(errors: "\((error as? SpotError)?.reason ?? error.localizedDescription)\n", code: 2)
            }
            switch await app.answer(to: request) {
            case .answered(let answer): return CommandAnswer(output: answer)
            case .closed: return CommandAnswer(errors: "The person closed the request without an answer.\n", code: 4)
            case .expired: return CommandAnswer(errors: "No answer came in \(words).\n", code: 5)
            case .stopped: return CommandAnswer(errors: "The request stopped before an answer came.\n", code: 1)
            case .full: return CommandAnswer(errors: "\(RequestStack.limit) requests already wait on the panel. Try again when one is answered.\n", code: 1)
            }
        }
    }
}
