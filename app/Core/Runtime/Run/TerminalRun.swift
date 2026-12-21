import Foundation

public struct TerminalRun {
    public struct End: Equatable, Sendable {
        public let code: Int32
        public let errors: String
    }

    static let errorLimit = 1 << 20
    private static let callID = 1

    public let spot: Spot
    public let handler: String?
    public let input: String?
    let inputs: [TextBlock.Field]
    let settings: [TextBlock.Field]
    let chosen: [String: [String: String]]
    let callers: SpotCallers?
    let environment: [String: String]?
    let folder: URL?
    let usage: StatsLog?
    let isDryRun: Bool
    let clock: RunClock
    let fetch: Fetch
    let account: Account?
    let runs: SpotRuns?

    public init(spot: Spot, handler: String?, input: String?) {
        self.init(spot: spot, handler: handler, input: input, inputs: [], settings: [], chosen: [:], callers: nil, environment: nil, folder: nil)
    }

    init(spot: Spot, handler: String?, input: String?, inputs: [TextBlock.Field], settings: [TextBlock.Field], chosen: [String: [String: String]], callers: SpotCallers?, environment: [String: String]?, folder: URL?, usage: StatsLog? = nil, isDryRun: Bool = false, clock: RunClock = RunClock(), fetch: Fetch = Fetch(), account: Account? = nil, runs: SpotRuns? = nil) {
        self.account = account
        self.runs = runs
        self.clock = clock
        self.fetch = fetch
        self.usage = usage
        self.isDryRun = isDryRun
        self.spot = spot
        self.handler = handler
        self.input = input
        self.inputs = inputs
        self.settings = settings
        self.chosen = chosen
        self.callers = callers
        self.environment = environment
        self.folder = folder
    }

    var called: String {
        handler ?? (spot.hasSheet ? ScriptEntry.show.name : ScriptEntry.press.name)
    }

    private func message(isInShow: Bool) -> Message {
        var message = isInShow ? ShowEvent.sheet.message(after: inputs) : Message(called, inputs: inputs + (isDryRun ? [Message.dryRun] : []))
        message.given = input
        message.settings = settings
        return message
    }

    private func reason(isInShow: Bool) -> String? {
        isInShow ? ShowEvent.sheet.name : isDryRun ? Message.dryRun.key : nil
    }

    public func start(isolation: isolated (any Actor)? = #isolation, frame: (String) -> Void) async -> End {
        if spot.reachesAccountKey {
            return End(code: 1, errors: "\(spot.name) reaches your account key, so it runs only in the Openspot panel. Open it there.\n")
        }
        let isInShow = called == ScriptEntry.show.name
        if spot.mode == .inline { return await inline(isInShow: isInShow, frame: frame) }
        if let remote = RemoteSpotCall(spot: spot, message: message(isInShow: isInShow), account: account, servers: fetch.choice) { return await self.answer(of: remote, limit: isInShow ? SpotRuns.showLimit : SpotRuns.runLimit, frame: frame) }
        let caller = callers?.issue(for: spot, reason: reason(isInShow: isInShow))
        let process = ScriptProcess(
            spot: spot, sending: spot.mode.stays ? nil : message(isInShow: isInShow), limit: isInShow ? SpotRuns.showLimit : nil,
            settings: chosen, errorLimit: Self.errorLimit, base: environment, folder: folder, clock: clock
        )
        usage?.track(process, of: spot.id)
        if let callers, let caller { callers.attach(process, to: caller) }
        return await withTaskCancellationHandler {
            do {
                let frames = process.start()
                if spot.mode.stays { process.send(message(isInShow: isInShow), id: Self.callID) }
                for try await text in frames {
                    let head = spot.mode.stays ? FrameRoot(text: text) : nil
                    if head?.isMark != true { frame(text) }
                    if head?.end == String(Self.callID) { process.end() }
                }
            } catch {
                if let last = process.failedFrame { frame(last) }
                let code: Int32 = if case .failed(let status, _, _)? = error as? SpotError { status } else { 1 }
                return end(of: error, errors: process.errors, code: code)
            }
            return End(code: 0, errors: process.errors)
        } onCancel: {
            process.stop()
        }
    }

    private func inline(isolation: isolated (any Actor)? = #isolation, isInShow: Bool, frame: (String) -> Void) async -> End {
        let script = await runs?.script(of: spot) ?? ownScript()
        defer { if runs == nil { script.end() } }
        let limit = isInShow ? SpotRuns.showLimit : spot.timeout(of: called)
        let call = InlineCall(arguments: [called], variables: ["OPENSPOT_ID": spot.id], input: message(isInShow: isInShow).text, reason: reason(isInShow: isInShow), limit: limit)
        script.send(call)
        let outcome = await withTaskCancellationHandler {
            await call.outcome(limit: limit, clock: clock)
        } onCancel: {
            call.stop()
        }
        switch outcome {
        case .frame(let text):
            if !text.isEmpty { frame(text) }
            return End(code: 0, errors: "")
        case .failed(let error):
            let code: Int32 = if case .failed(let status, _, _)? = error as? SpotError { status } else { 1 }
            return end(of: error, errors: "", code: code)
        case .dropped:
            return End(code: 1, errors: "\(spot.name) ended before it answered.\n")
        }
    }

    private func ownScript() -> InlineScript {
        let base = environment ?? ProcessInfo.processInfo.environment
        let env = SpotEnv(spot: spot, cache: .standard(environment: base), fetch: fetch, clock: clock, authorization: Authorization(caller: spot, account: account, servers: fetch.choice))
        return InlineScript(spot: spot, api: nil, callers: callers, limit: SpotRuns.showLimit, settings: chosen, base: base, env: env)
    }

    private func answer(isolation: isolated (any Actor)? = #isolation, of call: RemoteSpotCall, limit: TimeInterval, frame: (String) -> Void) async -> End {
        let session = fetch.session()
        defer { session.finishTasksAndInvalidate() }
        switch await call.exchange(through: fetch, in: session, limit: limit).frame {
        case .success(let text):
            if !text.isEmpty { frame(text) }
            return End(code: 0, errors: "")
        case .failure(let error):
            return end(of: error, errors: "")
        }
    }

    private func end(of error: Error, errors: String, code: Int32 = 1) -> End {
        if error as? SpotError == .timedOut { return End(code: 5, errors: errors + "\(spot.name) took too long, so Openspot stopped it.\n") }
        return End(code: code, errors: errors.isEmpty ? SpotRuns.reason(error) + "\n" : errors)
    }
}
