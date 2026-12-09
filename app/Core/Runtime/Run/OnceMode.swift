import Foundation

@MainActor
class OnceMode: ScriptMode {
    typealias Source = (stream: AsyncThrowingStream<String, Error>, script: ScriptProcess?)

    weak var run: SpotRun?
    let runs: SpotRuns

    required init(runs: SpotRuns) {
        self.runs = runs
    }

    nonisolated deinit {}

    class var answersInApp: Bool {
        false
    }

    func source(of call: Call, in run: SpotRun) -> Source? {
        guard let process = run.startProcess(sending: run.message(of: call.request, values: run.fieldValues), for: call) else { return nil }
        call.made.halt = { [weak script = process.script] in script?.stop() }
        call.onLimit = { [weak script = process.script] in script?.stop(because: SpotError.timedOut) }
        return (process.start(), process.script)
    }

    func send(_ call: Call) -> Bool {
        guard let run else { return false }
        run.track(call)
        guard let (stream, script) = source(of: call, in: run) else {
            run.finish(call, .failed(SpotError.failed(1, "\(run.spot.name) runs \(SpotRun.workerLimit) programs already, so Openspot did not start one more. Stop one in its ⌘K menu, then try again.")))
            return true
        }
        let spot = run.spot
        Task { [weak run, runs] in
            var end = ScriptCall.End.ended
            var isOpen = true
            var after: String?
            var tail: [String] = []
            do {
                for try await frame in stream {
                    let root = FrameRoot(text: frame)
                    if let named = root.call ?? root.end, !["", "0"].contains(named) { continue }
                    guard isOpen else {
                        guard !root.isMark, !call.made.isStopped, let run else { continue }
                        runs.add(frame, to: &tail)
                        let next = await FrameStream.next(frame, after: after)
                        after = next.drawn
                        await run.take(next.text, await runs.intake(next.text, of: spot))
                        continue
                    }
                    guard !call.made.isStopped else { continue }
                    call.heard()
                    runs.add(frame, to: &call.frames)
                    if !root.isMark {
                        let next = await FrameStream.next(frame, after: call.patches ? call.drawn : nil)
                        call.drawn = next.drawn
                        let lines = await runs.intake(next.text, of: spot)
                        guard !call.made.isStopped else { continue }
                        if let run {
                            await run.take(next.text, lines, of: call)
                            if case .ask(.show) = call.request.purpose, lines.isPicture, !run.isWanted, !call.made.isStopped { run.stop(call.made) }
                        }
                    }
                    guard root.end != nil, !call.made.isStopped else { continue }
                    isOpen = false
                    after = call.drawn
                    await Self.close(call, .ended, errors: "", in: run, runs: runs)
                }
            } catch {
                end = .failed(error)
            }
            let errors = script?.errors ?? ""
            guard isOpen else {
                if case .failed = end { runs.record(spot, call.request.handler, input: nil, frames: tail, errors: errors, end: end, event: call.request.event, started: call.made.started, begin: call.begin) }
                return
            }
            if let failed = script?.failedFrame { call.frames.append(failed) }
            await Self.close(call, call.made.isStopped ? .stopped : end, errors: errors, in: run, runs: runs)
        }
        return true
    }

    static func close(_ call: Call, _ end: ScriptCall.End, errors: String, in run: SpotRun?, runs: SpotRuns) async {
        guard let run else { return call.close(in: runs.callers) }
        await run.takeEnd(of: call, end)
        run.finish(call, end, errors: errors)
    }
}
