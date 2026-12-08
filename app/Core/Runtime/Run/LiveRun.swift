import Foundation

@MainActor
public final class LiveRun: Identifiable {
    public let id = UUID()
    public let title: String
    public let started: Date
    let call: ScriptCall
    let process: ScriptProcess

    init(title: String, call: ScriptCall, process: ScriptProcess) {
        self.title = title
        started = call.started
        self.call = call
        self.process = process
    }

    nonisolated deinit {}

    var isAct: Bool {
        call.isAct
    }
}
