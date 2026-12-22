import Foundation

@MainActor
final class OpenCall {
    var request: SpotRun.Call
    let made: ScriptCall
    let begin = Date()
    var frames: [String] = []
    var drawn: String?
    var hasAnswer = false
    var answered: TimeInterval?
    var marks: Set<Mark> = []
    var lastHead: Frame?
    var pushed: Frame?
    var selected: String?
    var form = Frame.empty
    var refusal: SpotError?
    var requestLine: String?

    enum Mark {
        case picture
        case page
        case closed
    }

    var keepsPanel: Bool {
        !marks.isEmpty
    }

    init(_ request: SpotRun.Call, waits: Bool = false, started: Date) {
        self.request = request
        let ask: SpotRun.Ask? = if case .ask(let ask) = request.purpose { ask } else { nil }
        made = ScriptCall(handler: request.handler, kind: ask != nil ? .read : waits ? .wait : .work, isAsking: ask?.isAnswer == false, key: request.key, started: started)
    }

    func outcome(_ end: ScriptCall.End) -> CallOutcome {
        let seconds = Date().timeIntervalSince(begin)
        var outcome = CallOutcome(seconds: seconds)
        if case .failed(let error) = end { outcome.failure = StatsLog.Failure(error) }
        if case .ask(.show) = request.purpose { outcome.reason = request.event?.name }
        if case .ask = request.purpose, case .ended = end { outcome.answered = answered ?? seconds }
        return outcome
    }

    nonisolated deinit {}
}
