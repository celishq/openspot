import Foundation

@MainActor
class OnceMode: ScriptMode {
    weak var run: SpotRun?
    private let runs: SpotRuns
    private let asking = AskingCalls()

    required init(runs: SpotRuns) {
        self.runs = runs
    }

    nonisolated deinit {}

    var isAsking: Bool {
        asking.isAsking
    }

    class var answersInApp: Bool {
        false
    }

    class func frames(of spot: Spot, _ message: Message, limit: TimeInterval?, reason: String?, variables: [String: String], call: OpenCall?, in runs: SpotRuns) -> Frames {
        runs.process(of: spot, message, limit: limit, reason: reason, variables: variables, call: call)
    }

    func send(_ call: OpenCall) -> Bool {
        guard let run else { return false }
        let request = call.request
        let made = call.made
        let spot = run.spot
        let values = run.fieldValues
        let (stream, halt, process) = runs.mode(of: run.spot).frames(of: run.spot, run.message(of: request, values: values), limit: request.limit, reason: request.event?.name, variables: [:], call: call, in: runs)
        made.halt = halt
        if let process { run.hold(process, of: call) }
        asking.open(call, in: run)
        Task { [weak run, runs, asking] in
            var end = ScriptCall.End.ended
            var isEnded = false
            var after: String?
            do {
                for try await frame in stream {
                    guard !made.isStopped || isEnded else { break }
                    runs.add(frame, to: &call.frames)
                    let next = await FrameStream.next(frame, after: isEnded ? after : call.drawn)
                    if isEnded { after = next.drawn } else { call.drawn = next.drawn }
                    let lines = await runs.intake(next.text, of: spot)
                    guard !made.isStopped || isEnded else { break }
                    guard let run else { continue }
                    if isEnded {
                        await run.take(next.text, lines)
                        continue
                    }
                    if !lines.isMark || !lines.hasEnd { await run.take(next.text, lines, of: call) }
                    if case .ask(.show) = request.purpose, lines.isPicture, !run.isWanted, !made.isStopped { run.stop(made) }
                    guard lines.hasEnd, !made.isStopped else { continue }
                    isEnded = true
                    await asking.close(call, .ended, errors: "", in: run)
                }
            } catch {
                end = .failed(error)
            }
            runs.dropFinished()
            if let failed = process?.failedFrame { call.frames.append(failed) }
            guard !isEnded else { return run?.ranOn(after: call, end, errors: process?.errors ?? "") ?? () }
            await asking.close(call, made.isStopped ? .stopped : end, errors: process?.errors ?? "", in: run)
        }
        return true
    }
}
