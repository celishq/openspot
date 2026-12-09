import Foundation

@MainActor
final class ScriptLink {
    private enum Retry {
        case allowed
        case givenUp(at: FileStamp?)
    }

    private static let failureLimit = 3
    private static let failureWindow: TimeInterval = 60

    weak var run: SpotRun?
    var standIn: ((OpenCall) -> Void)?
    private let runs: SpotRuns
    private let asking = AskingCalls()
    private var failures: [Date] = []
    private var stamp: FileStamp?
    private var retry = Retry.allowed

    init(runs: SpotRuns) {
        self.runs = runs
    }

    nonisolated deinit {}

    var isAsking: Bool {
        asking.isAsking
    }

    private var isInline: Bool {
        standIn == nil && run.map { FrameSource($0.spot) == .inline } == true
    }

    @discardableResult
    func send(_ call: OpenCall) -> Bool {
        guard let run else { return false }
        if let standIn {
            asking.open(call, in: run)
            standIn(call)
            return true
        }
        return isInline ? sendInline(call, in: run) : sendFrames(call, in: run)
    }

    func close(_ call: OpenCall, _ end: ScriptCall.End) async {
        await asking.close(call, end, errors: "", in: run)
    }

    func settle() {
        guard let run, let server = run.server else { return }
        if run.isWanted || run.spot.showsAtLaunch {
            server.isAway = false
            return
        }
        guard !server.isAway else { return }
        server.isAway = true
        server.tell(ShowEvent.event(EventName.panelAway, value: nil).message())
    }

    func scanned(_ stamp: FileStamp?) {
        defer { self.stamp = stamp }
        guard stamp != self.stamp else { return }
        if case .givenUp(let at) = retry, stamp != at {
            retry = .allowed
            failures = []
        }
        guard self.stamp != nil, let run, let server = run.server else { return }
        run.server = nil
        server.stopProcess()
        if run.spot.showsAtLaunch { run.showToEnd(event: .event(EventName.appLaunch, value: nil)) }
    }

    func end() {
        guard isInline, let run else { return }
        runs.dropScript(of: run.spot.id)
        asking.dropAll()
    }

    private func sendFrames(_ call: OpenCall, in run: SpotRun) -> Bool {
        let request = call.request
        let made = call.made
        let spot = run.spot
        let message = run.message(of: request, values: run.fieldValues)
        let frames: SpotRuns.Frames
        if let server = run.server {
            server.caller?.reason = request.event?.name
            server.caller?.attach(call, as: SpotCaller.Request(call))
            let (stream, halt) = server.open(message)
            frames = (stream, halt, nil)
        } else {
            guard case .allowed = retry else { return false }
            frames = runs.frames(of: spot, message, limit: request.limit, reason: request.event?.name, variables: [:], call: call)
        }
        let (stream, halt, process) = frames
        made.halt = halt
        if let process { run.hold(process, of: call) }
        asking.open(call, in: run)
        Task { [weak self, weak run, runs, asking] in
            var end = ScriptCall.End.ended
            var isEnded = false
            var after: String?
            do {
                for try await printed in stream {
                    guard !made.isStopped || isEnded else { break }
                    var frame = printed
                    if isEnded, let server = run?.server, server.process === process {
                        guard let outside = server.answer(printed) else { continue }
                        frame = outside
                    }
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
                    if !lines.isMark || !lines.marks.hasEnd { await run.take(next.text, lines, of: call) }
                    if case .ask(.show) = request.purpose, lines.isPicture, !run.isWanted, !run.spot.showsAtLaunch, !made.isStopped { run.stop(made) }
                    guard lines.marks.hasEnd, !made.isStopped else { continue }
                    isEnded = true
                    await asking.close(call, .ended, errors: "", in: run)
                }
            } catch {
                end = .failed(error)
            }
            runs.dropFinished()
            if let server = run?.server, server.process === process {
                server.end()
                run?.server = nil
            }
            if let failed = process?.failedFrame { call.frames.append(failed) }
            guard !isEnded else {
                if case .failed = end { self?.failedAfterEnd() }
                return run?.ranOn(after: call, end, errors: process?.errors ?? "") ?? ()
            }
            await asking.close(call, made.isStopped ? .stopped : end, errors: process?.errors ?? "", in: run)
        }
        return true
    }

    private func failedAfterEnd() {
        guard let run else { return }
        let time = runs.clock.now()
        failures = failures.filter { time.timeIntervalSince($0) < Self.failureWindow } + [time]
        guard failures.count >= Self.failureLimit, case .allowed = retry else { return }
        retry = .givenUp(at: stamp)
        let text = "\(run.spot.name) failed \(Self.failureLimit) times in one minute. Openspot will not start it again until its file changes."
        runs.usage.failed(run.spot, fault: text, at: time)
        run.onReport(.toast(.failure(text)))
    }

    private func sendInline(_ call: OpenCall, in run: SpotRun) -> Bool {
        let request = call.request
        let message = run.message(of: request, values: run.fieldValues)
        let inline = InlineCall(arguments: [message.handler], input: message.text, reason: request.event?.name, limit: runs.limit(of: message.handler, given: request.limit), opened: call, request: SpotCaller.Request(call))
        call.made.halt = { inline.stop() }
        asking.open(call, in: run)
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

    private func take(_ outcome: InlineCall.Outcome, of call: OpenCall) {
        let made = call.made
        guard let run else {
            asking.drop(made)
            return
        }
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
        Task { [weak run, runs, asking] in
            var end = first
            if let run, let text {
                let lines = await runs.intake(text, of: run.spot)
                if made.isStopped { end = .stopped } else { await run.take(text, lines, of: call) }
            }
            await asking.close(call, end, errors: errors, in: run)
        }
    }

    private static func errors(of end: ScriptCall.End) -> String {
        guard case .failed(let error) = end else { return "" }
        return SpotRuns.reason(error) + "\n"
    }
}
