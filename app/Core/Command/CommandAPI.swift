import Foundation

public final class CommandAPI: @unchecked Sendable {
    public typealias Work = @Sendable () async -> CommandAnswer

    let mac: Mac
    let system = KeptSystem()
    private let raise: (@Sendable (AppSignal) async -> Void)?
    let app: (any RunningApp)?
    let places: AppPlaces
    let account: Account?
    private(set) weak var runs: SpotRuns?
    private let calendar: CalendarCalls
    private let reminders: RemindersCalls
    let nouns: [CommandNoun]

    public init(mac: Mac, places: AppPlaces, raise: (@Sendable (AppSignal) async -> Void)? = nil, app: (any RunningApp)? = nil, runs: SpotRuns? = nil, nouns: [CommandNoun] = CommandNoun.all) {
        self.mac = mac
        self.places = places
        account = app.map { app in Account(store: places.account, allows: { await app.allows($0) }, chains: places.knownChains, registries: { places.readRegistries() }) }
        self.runs = runs
        self.raise = raise
        self.app = app
        self.nouns = nouns
        calendar = CalendarCalls(mac: mac.calendar)
        reminders = RemindersCalls(mac: mac.reminders)
    }

    public func request(_ request: CommandRequest, from peer: pid_t) -> CommandRequest {
        guard let runs else { return request }
        var request = request
        request.caller = runs.callers.caller(of: peer)
        return request
    }

    public func call(of request: CommandRequest) -> CommandLineCall? {
        let (spot, reason) = values(of: request)
        return CommandLineCall(arguments: request.arguments, spot: spot, reason: reason, nouns: nouns)
    }

    private func values(of request: CommandRequest) -> (spot: String?, reason: String?) {
        guard runs != nil else { return (places.environment[CallWords.spotVariable], nil) }
        let spot = request.caller?.spot.id
        return (spot?.isEmpty == false ? spot : nil, request.caller?.reason)
    }

    private func caller(of request: CommandRequest) -> Spot? {
        runs == nil ? nil : request.caller?.spot
    }

    public func admit(_ call: CommandLineCall, request: CommandRequest) -> CommandLineCall {
        guard !call.isFault, !call.rule.flags.contains(.reachesKey), let runs, let caller = caller(of: request) else { return call }
        if let refusal = call.rule.onlyPerson, !caller.isBuiltIn, !(call.rule.flags.contains(.openToCore) && places.spots.isCore(caller)), !(call.rule.flags.contains(.openToPress) && request.caller?.isPressed == true) {
            return CommandLineCall(name: call.name, call: CallFault.refused("\(caller.name) \(refusal)"))
        }
        guard let needed = call.use else { return call }
        guard caller.grants(needed) else {
            let refusal = UseRefusal(spot: caller, call: needed)
            Task { @MainActor in runs.refused(refusal) }
            return CommandLineCall(name: call.name, call: CallFault.undeclared(refusal))
        }
        if needed.use == .clipboardRead, let refusal = caller.clipboardRefusal(request.caller?.request) {
            return CommandLineCall(name: call.name, call: CallFault.refused(refusal))
        }
        if let refusal = Self.unlisted(needed, arguments: request.arguments, by: caller) {
            return CommandLineCall(name: call.name, call: CallFault.refused(refusal))
        }
        Task { @MainActor in runs.used(needed, by: caller) }
        runs.usage.used(call.name, by: caller.id)
        return call
    }

    static func unlisted(_ needed: SpotUseCall, arguments: [String], by caller: Spot) -> String? {
        if needed.use == .app, let calls = caller.listed[.app] {
            let name = arguments.prefix(2).joined(separator: " ")
            guard calls.keys.contains(name) else { return "\(caller.name) calls `openspot \(name)`, which its [uses.app] doesn't list. Add \"\(name)\" there." }
        }
        if needed.use == .spots, arguments.first == "timeline", !caller.isBuiltIn, !caller.uses.contains(.timeline) {
            return "\(caller.name) reads the timeline of another spot, which needs `timeline` beside `spots` in the `uses` of its spot.toml."
        }
        if needed.use == .spots, caller.listed[.spots] != nil, arguments.first == "timeline", arguments.contains("--all") {
            return "\(caller.name) reads the timeline of every spot, but its [uses.spots] lists only some. Read each one with --spot <id>."
        }
        if needed.use == .spots, let spots = caller.listed[.spots], let target = target(in: arguments), target != caller.id, !spots.keys.contains(target) {
            return "\(caller.name) reaches the spot \(target), which its [uses.spots] doesn't list. Add \"\(target)\" there."
        }
        return nil
    }

    private static func target(in arguments: [String]) -> String? {
        if let flag = arguments.firstIndex(of: "--spot"), arguments.indices.contains(flag + 1) { return arguments[flag + 1] }
        guard arguments.first == "spot", arguments.count > 2 else { return nil }
        return arguments[2].hasPrefix("-") ? nil : arguments[2]
    }

    public func work(for request: CommandRequest, stdin: any ByteStream = DataStream(), isSandboxed: Bool = false, output: CommandOutput? = nil) -> Work? {
        guard let call = call(of: request) else { return nil }
        return work(for: admit(call, request: request), request: request, stdin: stdin, isSandboxed: isSandboxed, output: output)
    }

    public func work(for call: CommandLineCall, request: CommandRequest, stdin: any ByteStream = DataStream(), isSandboxed: Bool = false, output: CommandOutput? = nil) -> Work? {
        guard let output else {
            let kept = CommandOutput()
            guard let work = work(for: call, request: request, stdin: stdin, isSandboxed: isSandboxed, output: kept) else { return nil }
            return {
                let answer = await work()
                let (output, errors) = kept.bytes(ending: answer)
                return CommandAnswer(output: String(decoding: output, as: UTF8.self), errors: errors, code: answer.code)
            }
        }
        let caller = caller(of: request)
        if call.rule.flags.contains(.startsScripts), caller?.isBuiltIn != true, isSandboxed || caller != nil { return nil }
        let (spot, reason) = values(of: request)
        let work = call.call.work(in: CallContext(
            mac: mac, api: self, request: request, places: places, app: app, runs: runs, account: account, secrets: places.secrets, trash: places.trash, raise: raise, caller: caller,
            spot: spot, isInShow: reason != nil, stdin: stdin, output: output, calendar: calendar, reminders: reminders, nouns: nouns
        ))
        guard let work, let spotCaller = request.caller, caller != nil else { return work }
        return {
            let answer = await work()
            spotCaller.note(answer.code == 0 ? nil : answer.fix)
            return answer
        }
    }
}
