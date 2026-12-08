import Foundation

@MainActor
class OnceMode: ScriptMode {
    private enum Retry {
        case allowed
        case givenUp(at: FileStamp?)
    }

    private static let failureLimit = 3
    private static let failureWindow: TimeInterval = 60

    weak var run: SpotRun?
    private let runs: SpotRuns
    private let asking = AskingCalls()
    private var failures: [Date] = []
    private var stamp: FileStamp?
    private var retry = Retry.allowed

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
        let message = run.message(of: request, values: values)
        let frames: Frames
        if let server = run.server {
            server.caller?.reason = request.event?.name
            server.caller?.attach(call, as: SpotCaller.Request(call))
            let (stream, halt) = server.open(message)
            frames = (stream, halt, nil)
        } else {
            guard case .allowed = retry else { return false }
            frames = runs.mode(of: run.spot).frames(of: run.spot, message, limit: request.limit, reason: request.event?.name, variables: [:], call: call, in: runs)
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
                    if !lines.isMark || !lines.hasEnd { await run.take(next.text, lines, of: call) }
                    if case .ask(.show) = request.purpose, lines.isPicture, !run.isWanted, !run.spot.showsAtLaunch, !made.isStopped { run.stop(made) }
                    guard lines.hasEnd, !made.isStopped else { continue }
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
}
