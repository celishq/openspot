import Foundation

@MainActor
public final class SpotProcess: Identifiable {
    public let id = UUID()
    public let title: String
    let serving = UUID()
    let script: ScriptProcess
    let caller: SpotCaller
    let first: UUID?
    let made: ScriptCall?

    init(spot: Spot, script: ScriptProcess, title: String, first: Call?) {
        self.script = script
        self.title = title
        self.first = first?.id
        made = first?.made
        caller = SpotCaller(spot: spot)
        script.link = first?.caller.link
        if let first { script.fix = { [caller = first.caller] in caller.takeFix() } }
        ProcessGroups.own(script, as: caller)
    }

    nonisolated deinit {}

    public var isAct: Bool {
        made?.isAct == true
    }

    func serves(_ call: UUID) -> Bool {
        call == serving
    }

    func start() -> AsyncThrowingStream<String, Error> {
        script.start()
    }

    func stop() {
        script.stop()
    }
}
