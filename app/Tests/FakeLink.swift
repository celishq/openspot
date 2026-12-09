import Foundation
@testable import OpenspotCore

@MainActor
final class FakeLink {
    weak var run: SpotRun?
    private(set) var sent: [OpenCall] = []

    func send(_ call: OpenCall) {
        sent.append(call)
    }

    func frame(_ text: String, of call: OpenCall) async {
        guard !call.made.isStopped else { return }
        call.frames.append(text)
        await run?.take(text, Frame(text: text), of: call)
    }

    func end(_ call: OpenCall, _ end: ScriptCall.End = .ended) async {
        await run?.callRoute.close(call, call.made.isStopped ? .stopped : end)
    }

    func arguments() -> [[String]] {
        sent.map { [$0.request.handler] + (SpotRun.item(of: $0.request.message).map { [$0] } ?? []) }
    }
}
