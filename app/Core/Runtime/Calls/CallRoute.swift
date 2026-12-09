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
    private var asking: [Call] = []
    private var failures: [Date] = []
    private var stamp: FileStamp?
    private var retry = Retry.allowed

    init(runs: SpotRuns) {
        self.runs = runs
    }

    nonisolated deinit {}

    var isAsking: Bool {
        asking.contains { !$0.isStopped }
    }

    @discardableResult
    func send(_ call: Call) -> Bool {
        guard let run else { return false }
        if server?.isOver == true { server = nil }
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

    func close(_ call: Call, _ end: Call.End, errors: String = "") async {
        let run = run
        await run?.takeEnd(of: call, end)
        asking.removeAll { $0 === call }
        run?.finish(call, end, errors: errors)
    }

    private func open(_ call: Call, in run: SpotRun) {
        if case .ask(let ask) = call.purpose, !ask.isAnswer { asking.append(call) }
        run.track(call)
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
        dropScript()
        if let server {
            self.server = nil
            server.end()
            server.stopProcess()
        }
        failures = []
        retry = .allowed
    }

    func dropScript() {
        guard let run, server == nil, FrameSource(run.spot).isInline else { return }
        runs.dropScript(of: run.spot.id)
        asking = []
    }

    private func follow(_ frames: SpotRuns.Frames, of call: Call, in run: SpotRun) -> Bool {
        let spot = run.spot
        let (stream, cancel, process) = frames
        call.onCancel = if let process, !call.isAct { process.stop } else { cancel }
        if let process { run.hold(process, of: call) }
        open(call, in: run)
        Task { [weak self, weak run, runs] in
            var end = Call.End.ended
            var owner = CallOwner()
            var isEnded = false
            var hasServed = false
            var after: String?
            do {
                for try await printed in stream {
                    guard !call.isStopped || isEnded else { break }
                    let read = await runs.reading(printed, of: spot)
                    let (taker, ended) = process == nil ? (CallOwner.first, []) : owner.take(read.marks)
                    let server = self?.server.flatMap { $0.process === process ? $0 : nil }
                    if server != nil { hasServed = true }
                    if taker == nil || taker == CallOwner.first { runs.add(printed, to: &call.frames) }
                    if !read.isMark, let taker, taker != CallOwner.first {
                        server?.yield(printed, to: taker)
                    } else if !read.isMark, taker == CallOwner.first {
                        let next = await FrameStream.next(printed, after: call.drawn)
                        call.drawn = next.drawn
                        let lines = await runs.intake(next.text, read: next.text == printed ? read : nil, of: spot)
                        guard !call.isStopped else { break }
                        if let run {
                            await run.take(next.text, lines, of: call)
                            if case .ask(.show) = call.purpose, lines.isPicture, !run.isWanted, !run.spot.showsAtLaunch, !call.isStopped { run.cancel(call) }
                        }
                    } else if !read.isMark {
                        let next = await FrameStream.next(printed, after: after)
                        after = next.drawn
                        let lines = await runs.intake(next.text, read: next.text == printed ? read : nil, of: spot)
                        await run?.take(next.text, lines, after: call, order: max(call.order, server?.newest ?? 0))
                    }
                    for id in ended where id != CallOwner.first { server?.close(id) }
                    guard ended.contains(CallOwner.first), !call.isStopped else { continue }
                    isEnded = true
                    await self?.close(call, .ended)
                }
            } catch {
                end = .failed(error)
            }
            runs.dropFinished()
            let served = self?.server.flatMap { $0.process === process ? $0 : nil }
            if let served {
                hasServed = true
                if case .failed(let error) = end { served.end(failing: error) } else { served.end() }
                self?.server = nil
            }
            if let failed = process?.failedFrame { call.frames.append(failed) }
            guard !isEnded else {
                if case .failed = end, hasServed { self?.failedAfterEnd() }
                return run?.ranOn(after: call, end, errors: process?.errors ?? "") ?? ()
            }
            await self?.close(call, call.isStopped ? .stopped : end, errors: process?.errors ?? "")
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
        open(call, in: run)
        _ = runs.send(inline, to: run.spot)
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
            asking.removeAll { $0 === call }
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
        Task { [weak self, weak run, runs] in
            var end = first
            if let run, let text {
                let lines = await runs.intake(text, of: run.spot)
                if call.isStopped { end = .stopped } else { await run.take(text, lines, of: call) }
            }
            await self?.close(call, end, errors: errors)
        }
    }

    private static func errors(of end: Call.End) -> String {
        guard case .failed(let error) = end else { return "" }
        return SpotRuns.reason(error) + "\n"
    }
}
