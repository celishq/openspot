import Foundation

@MainActor
final class InlineMode: ScriptMode {
    weak var run: SpotRun?
    private let runs: SpotRuns

    init(runs: SpotRuns) {
        self.runs = runs
    }

    nonisolated deinit {}

    static func frames(of spot: Spot, _ message: Message, limit: TimeInterval?, reason: String?, variables: [String: String], call: OpenCall?, in runs: SpotRuns) -> Frames {
        let limit = runs.limit(of: message.handler, in: spot, given: limit).seconds
        let inline = InlineCall(arguments: [message.handler], variables: runs.variables(of: spot, given: variables), input: message.text, reason: reason, limit: limit, clock: runs.clock)
        runs.script(of: spot).send(inline)
        let (stream, halt) = runs.answered {
            switch await inline.outcome() {
            case .frame(let text): return text
            case .failed(let error): throw error
            case .dropped: return ""
            }
        }
        return (stream, {
            inline.stop()
            halt()
        }, nil)
    }

    func send(_ call: OpenCall) -> Bool {
        guard let run else { return false }
        let request = call.request
        let message = run.message(of: request, values: run.fieldValues)
        let inline = InlineCall(arguments: [message.handler], input: message.text, reason: request.event?.name, limit: runs.limit(of: message.handler, in: run.spot, given: request.limit).seconds, opened: call, request: SpotCaller.Request(call), clock: runs.clock)
        call.made.halt = { [weak inline] in inline?.stop() }
        run.track(call.made)
        runs.script(of: run.spot).send(inline)
        runs.meter.inlineSends += 1
        let wait = { (deadline: DispatchTime) in
            self.runs.meter.countWait(until: deadline)
            let outcome = inline.wait(until: deadline) { outcome in
                Task { @MainActor in self.take(outcome, of: call) }
            }
            if let outcome { self.take(outcome, of: call) }
        }
        switch request.purpose {
        case .ask(.answer) where runs.answerWaits != nil: runs.answerWaits?.append(wait)
        case .form: wait(.now())
        default: wait(.now() + runs.frameWait)
        }
        return true
    }

    func end() {
        if let run { runs.dropScript(of: run.spot.id) }
        run?.endAsks()
    }

    private func take(_ outcome: InlineCall.Outcome, of call: OpenCall) {
        let made = call.made
        guard let run else { return }
        var text: String?
        var end = ScriptCall.End.stopped
        switch outcome {
        case .frame(let frame) where !made.isStopped:
            text = frame
            end = .ended
        case .failed(let error) where !made.isStopped:
            end = .failed(error)
        default:
            break
        }
        call.frames = text.map { [$0] } ?? []
        let errors = Self.errors(of: end)
        if case .ask(.answer(let query)) = call.request.purpose {
            return run.take(answers: text, to: query, of: call, end, errors: errors)
        }
        if case .ask(.search(let query)) = call.request.purpose, let text, run.takes(search: text, to: query, of: call, end, errors: errors) {
            return
        }
        let first = end
        Task { [weak run, runs] in
            var end = first
            if let run, let text {
                let lines = await runs.intake(text, of: run.spot)
                if made.isStopped { end = .stopped } else { await run.take(text, lines, of: call) }
            }
            await run?.close(call, end, errors: errors)
        }
    }

    private static func errors(of end: ScriptCall.End) -> Data {
        guard case .failed(let error) = end else { return Data() }
        return Data((SpotError.reason(of: error) + "\n").utf8)
    }
}
