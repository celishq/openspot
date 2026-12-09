import Foundation

@MainActor
class OnceMode: ScriptMode {
    typealias Source = (stream: AsyncThrowingStream<String, Error>, process: SpotProcess?)

    weak var run: SpotRun?
    let runs: SpotRuns
    private var stamp: FileStamp?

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
        return (process.start(), process)
    }

    func send(_ call: Call) -> Bool {
        guard let run else { return false }
        if let server = run.server, let serving = server.serving, !serving.hasEnded {
            serve(call, by: server, serving, in: run)
            return true
        }
        run.track(call)
        guard let (stream, process) = source(of: call, in: run) else {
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
                    if let named = root.call ?? root.end, !["", "0"].contains(named) {
                        if let number = Int(named), let serving = process?.serving, let served = serving.call(number), let run {
                            if await Self.take(frame, root, of: served, in: run, runs: runs) { _ = serving.close(number) }
                        }
                        continue
                    }
                    guard isOpen else {
                        guard root.call == nil, root.end == nil, !root.isMark, !call.made.isStopped, let run else { continue }
                        runs.add(frame, to: &tail)
                        let next = await FrameStream.next(frame, after: after)
                        after = next.drawn
                        await run.take(next.text, await runs.intake(next.text, of: spot))
                        continue
                    }
                    guard !call.made.isStopped else { continue }
                    guard let run else { continue }
                    guard await Self.take(frame, root, of: call, in: run, runs: runs) else { continue }
                    isOpen = false
                    after = call.drawn
                }
            } catch {
                end = .failed(error)
            }
            if let process { run?.unserve(process) }
            let errors = process?.script.errors ?? ""
            guard isOpen else {
                if case .failed = end { runs.record(spot, call.request.handler, input: nil, frames: tail, errors: errors, end: end, event: call.request.event, started: call.made.started, begin: call.begin) }
                return
            }
            if let failed = process?.script.failedFrame { call.frames.append(failed) }
            await Self.close(call, call.made.isStopped ? .stopped : end, errors: errors, in: run, runs: runs)
        }
        return true
    }

    private static func take(_ frame: String, _ root: FrameRoot, of call: Call, in run: SpotRun, runs: SpotRuns) async -> Bool {
        guard !call.made.isStopped, !call.isClosed else { return false }
        call.heard()
        runs.add(frame, to: &call.frames)
        if !root.isMark {
            let next = await FrameStream.next(frame, after: call.patches ? call.drawn : nil)
            call.drawn = next.drawn
            let lines = await runs.intake(next.text, of: run.spot)
            guard !call.made.isStopped, !call.isClosed else { return false }
            await run.take(next.text, lines, of: call)
            if case .ask(.show) = call.request.purpose, lines.isPicture, !run.isWanted, !call.made.isStopped { run.stop(call.made) }
        }
        guard root.end != nil, !call.made.isStopped, !call.isClosed else { return false }
        await close(call, .ended, errors: "", in: run, runs: runs)
        return true
    }

    private func serve(_ call: Call, by server: SpotProcess, _ serving: SpotServer, in run: SpotRun) {
        run.track(call)
        let (number, evicted) = serving.open(call, message: run.message(of: call.request, values: run.fieldValues))
        if let evicted { run.finish(evicted, .stopped) }
        call.made.halt = { [weak run, weak serving] in
            guard serving?.stop(number) != nil else { return }
            run?.finish(call, .stopped)
        }
        call.onLimit = { [weak run, weak serving, weak script = server.script] in
            guard serving?.close(number) != nil else { return }
            run?.finish(call, .failed(SpotError.timedOut))
            script?.stop(because: SpotError.timedOut)
        }
    }

    func tell(_ message: Message) -> Bool {
        guard let serving = run?.server?.serving, !serving.hasEnded else { return false }
        serving.tell(message)
        return true
    }

    func settle() {
        guard let run, let serving = run.server?.serving, !serving.hasEnded else { return }
        serving.settle(isWanted: run.isWanted)
    }

    func scanned(_ stamp: FileStamp?) {
        defer { self.stamp = stamp }
        guard let old = self.stamp, old != stamp else { return }
        run?.server?.stop()
    }

    static func close(_ call: Call, _ end: ScriptCall.End, errors: String, in run: SpotRun?, runs: SpotRuns) async {
        guard let run else { return call.close(in: runs.callers) }
        await run.takeEnd(of: call, end)
        run.finish(call, end, errors: errors)
    }
}
