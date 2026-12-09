import Foundation
@testable import OpenspotCore

@MainActor
final class FakeMode: ScriptMode {
    weak var run: SpotRun?
    private(set) var sent: [Call] = []

    init() {}

    init(runs: SpotRuns) {}

    func send(_ call: Call) -> Bool {
        sent.append(call)
        run?.track(call)
        return true
    }

    func frame(_ text: String, of call: Call) async {
        guard !call.made.isStopped else { return }
        call.frames.append(text)
        await run?.take(text, Frame(text: text), of: call)
    }

    func end(_ call: Call, _ end: ScriptCall.End = .ended) async {
        let last = call.made.isStopped ? .stopped : end
        await run?.takeEnd(of: call, last)
        run?.finish(call, last)
    }

    func arguments() -> [[String]] {
        sent.map { [$0.request.handler] + (SpotRun.item(of: $0.request.message).map { [$0] } ?? []) }
    }
}
