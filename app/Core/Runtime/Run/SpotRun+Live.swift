import Foundation

extension SpotRun {
    func hold(_ process: ScriptProcess, of call: Call) {
        let handler = call.handler
        call.title = (try? spot.action(handler)).flatMap(\.title) ?? (handler == ScriptEntry.press.name ? spot.name : handler)
        call.process = process
        process.onExit { [weak self] _ in
            Task { @MainActor in self?.release(call) }
        }
    }

    public func stop(_ call: Call) {
        if !call.isEnded { halt(call) }
        call.process?.stop()
    }

    func stopLive() {
        calls.filter(\.isLive).forEach(stop)
    }

    private func release(_ call: Call) {
        call.process = nil
        if call.isEnded { calls.removeAll { $0 === call } }
    }
}
