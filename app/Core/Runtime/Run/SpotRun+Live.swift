import Foundation

extension SpotRun {
    func hold(_ process: ScriptProcess, of call: Call) {
        let handler = call.handler
        call.title = (try? spot.action(handler)).flatMap(\.title) ?? spot.name
        call.process = process
        live.append(call)
        if live.count > Self.liveLimit { stop(live.removeFirst()) }
        process.onExit { [weak self] _ in
            Task { @MainActor in self?.release(call) }
        }
    }

    public func stop(_ call: Call) {
        if !call.isEnded { halt(call) }
        call.process?.stop()
    }

    func stopLive() {
        live.forEach(stop)
    }

    private func release(_ call: Call) {
        call.process = nil
        live.removeAll { $0 === call }
    }
}
