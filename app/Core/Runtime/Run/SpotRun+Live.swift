import Foundation

extension SpotRun {
    public var calls: [ScriptCall] {
        made.filter { !$0.isEnded }
    }

    public var live: [ScriptCall] {
        made.filter { $0.process != nil }
    }

    public var liveActs: [ScriptCall] {
        live.filter(\.isAct)
    }

    func hold(_ process: ScriptProcess, of call: OpenCall) {
        let made = call.made
        let handler = call.request.handler
        made.title = (try? spot.action(handler)).flatMap(\.title) ?? (handler == ScriptEntry.press.name ? spot.name : handler)
        made.process = process
        process.onExit { [weak self] _ in
            Task { @MainActor in self?.release(made) }
        }
    }

    public func stop(liveRun id: UUID) {
        guard let call = live.first(where: { $0.id == id }) else { return }
        if !call.isEnded { stop(call) }
        call.process?.stop()
    }

    func stopLive() {
        live.forEach { stop(liveRun: $0.id) }
    }

    private func release(_ call: ScriptCall) {
        call.process = nil
        if call.isEnded { made.removeAll { $0 === call } }
    }
}
