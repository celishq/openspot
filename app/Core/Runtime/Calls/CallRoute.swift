import Foundation

@MainActor
final class CallRoute {
    private enum Retry {
        case allowed
        case givenUp(at: FileStamp?)
    }

    private static let failureLimit = 3
    private static let failureWindow: TimeInterval = 60

    weak var run: SpotRun?
    var server: SpotServer? {
        didSet { if server != nil { onServe() } }
    }
    var onServe: () -> Void = {}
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

    @discardableResult
    func send(_ call: Call) -> Bool {
        guard let run else { return false }
        if let server {
            let (stream, cancel) = server.open(run.message(of: call, values: run.fieldValues), for: call)
            return follow((stream, cancel, nil), of: call, in: run)
        }
        switch FrameSource(run.spot) {
        case .inline:
            return sendInline(call, in: run)
        case .process, .host:
            guard case .allowed = retry else { return false }
            let message = run.message(of: call, values: run.fieldValues)
            return follow(runs.frames(of: run.spot, message, limit: call.limit, reason: call.event?.name, variables: [:], call: call), of: call, in: run)
        }
    }

    func close(_ call: Call, _ end: Call.End) async {
        await asking.close(call, end, errors: "", in: run)
    }

    func settle() {
        guard let run, let server else { return }
        server.settle(isWanted: run.isWanted || run.spot.showsAtLaunch)
    }

    func scanned(_ stamp: FileStamp?) {
        defer { self.stamp = stamp }
        guard stamp != self.stamp else { return }
        if case .givenUp(let at) = retry, stamp != at {
            retry = .allowed
            failures = []
        }
        guard self.stamp != nil, let run, let server else { return }
        self.server = nil
        server.end()
        server.stopProcess()
        if run.spot.showsAtLaunch { run.showToEnd(event: .event(EventName.appLaunch, value: nil)) }
    }

    func restart() {
        end()
        if let server {
            self.server = nil
            server.end()
            server.stopProcess()
        }
        failures = []
        retry = .allowed
    }

    func end() {
        guard let run, server == nil, FrameSource(run.spot).isInline else { return }
        runs.dropScript(of: run.spot.id)
        asking.dropAll()
    }

    private func follow(_ frames: SpotRuns.Frames, of call: Call, in run: SpotRun) -> Bool {
        let spot = run.spot
        let (stream, cancel, process) = frames
        call.onCancel = if let process, !call.isAct { process.stop } else { cancel }
        if let process { run.hold(process, of: call) }
        asking.open(call, in: run)
        Task { [weak self, weak run, runs, asking] in
            var end = Call.End.ended
            var isEnded = false
            var after: String?
            do {
                for try await printed in stream {
                    guard !call.isStopped || isEnded else { break }
                    var frame = printed
                    if isEnded, let server = self?.server, server.process === process {
                        let read = await Frame.reading(printed, kinds: spot.kinds)
                        runs.served = (spot.id, printed, read)
                        guard let outside = server.answer(printed, read: read) else { continue }
                        frame = outside
                    }
                    runs.add(frame, to: &call.frames)
                    let next = await FrameStream.next(frame, after: isEnded ? after : call.drawn)
                    if isEnded { after = next.drawn } else { call.drawn = next.drawn }
                    let lines = await runs.intake(next.text, of: spot)
                    guard !call.isStopped || isEnded else { break }
                    guard let run else { continue }
                    if isEnded {
                        let served = self?.server.flatMap { $0.process === process ? $0.newest : nil } ?? 0
                        await run.take(next.text, lines, after: call, order: max(call.order, served))
                        continue
                    }
                    if !lines.isMark || !lines.marks.hasEnd { await run.take(next.text, lines, of: call) }
                    if case .ask(.show) = call.purpose, lines.isPicture, !run.isWanted, !run.spot.showsAtLaunch, !call.isStopped { run.cancel(call) }
                    guard lines.marks.hasEnd, !call.isStopped else { continue }
                    isEnded = true
                    await asking.close(call, .ended, errors: "", in: run)
                }
            } catch {
                end = .failed(error)
            }
            runs.dropFinished()
            if let server = self?.server, server.process === process {
                server.end()
                self?.server = nil
            }
            if let failed = process?.failedFrame { call.frames.append(failed) }
            guard !isEnded else {
                if case .failed = end, call.hasServed { self?.failedAfterEnd() }
                return run?.ranOn(after: call, end, errors: process?.errors ?? "") ?? ()
            }
            await asking.close(call, call.isStopped ? .stopped : end, errors: process?.errors ?? "", in: run)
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

    private func sendInline(_ call: Call, in run: SpotRun) -> Bool {
        let message = run.message(of: call, values: run.fieldValues)
        let inline = InlineCall(arguments: [message.handler], input: message.text, limit: runs.limit(of: message.handler, given: call.limit), opened: call, request: RunLink.Request(call))
        call.onCancel = { inline.cancel() }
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
        switch call.purpose {
        case .ask(.answer) where runs.answerWaits != nil: runs.answerWaits?.append(wait)
        case .form: wait(.now())
        default: wait(.now() + runs.frameWait)
        }
        return true
    }

    private func take(_ outcome: InlineCall.Outcome, of call: Call) {
        guard let run else {
            asking.drop(call)
            return
        }
        var text: String?
        var end = Call.End.stopped
        switch outcome {
        case .frame(let frame) where !call.isStopped:
            text = frame
            end = .ended
        case .failed(let error) where !call.isStopped:
            end = .failed(error)
        default:
            break
        }
        call.frames = text.map { [$0] } ?? []
        let errors = Self.errors(of: end)
        if case .ask(.answer(let query)) = call.purpose {
            return run.take(answers: text, to: query, of: call, end, errors: errors)
        }
        if case .ask(.search(let query)) = call.purpose, let text, run.takes(search: text, to: query, of: call, end, errors: errors) {
            return
        }
        let first = end
        Task { [weak run, runs, asking] in
            var end = first
            if let run, let text {
                let lines = await runs.intake(text, of: run.spot)
                if call.isStopped { end = .stopped } else { await run.take(text, lines, of: call) }
            }
            await asking.close(call, end, errors: errors, in: run)
        }
    }

    private static func errors(of end: Call.End) -> String {
        guard case .failed(let error) = end else { return "" }
        return SpotRuns.reason(error) + "\n"
    }
}
