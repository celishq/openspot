import Foundation

@MainActor
final class AskingCalls {
    private var calls: [Call] = []

    nonisolated deinit {}

    var isAsking: Bool {
        calls.contains { !$0.isStopped }
    }

    func open(_ call: Call, in run: SpotRun) {
        if case .ask(let ask) = call.purpose, !ask.isAnswer { calls.append(call) }
        run.track(call)
    }

    func close(_ call: Call, _ end: Call.End, errors: String, in run: SpotRun?) async {
        await run?.takeEnd(of: call, end)
        drop(call)
        run?.finish(call, end, errors: errors)
    }

    func drop(_ call: Call) {
        calls.removeAll { $0 === call }
    }

    func dropAll() {
        calls = []
    }
}
