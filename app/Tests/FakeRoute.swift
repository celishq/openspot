import Foundation
@testable import OpenspotCore

@MainActor
final class FakeRoute {
    weak var run: SpotRun?
    private(set) var sent: [Call] = []

    func send(_ call: Call) {
        sent.append(call)
    }

    func frame(_ text: String, of call: Call) async {
        guard !call.isStopped else { return }
        call.frames.append(text)
        await run?.take(text, Frame(text: text), of: call)
    }

    func end(_ call: Call, _ end: Call.End = .ended) async {
        await run?.callRoute.close(call, call.isStopped ? .stopped : end)
    }

    func arguments() -> [[String]] {
        sent.map { [$0.handler] + (SpotRun.item(of: $0.message).map { [$0] } ?? []) }
    }
}
